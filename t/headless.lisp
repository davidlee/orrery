(in-package #:orrery/tests)

;;; Integration helpers: a headless river to drive orrery against, keys typed
;;; with wtype, and what the tests observe of the result.

(defun wait-for (thunk &key (timeout 10) (interval 0.05))
  "Call THUNK until it returns true or TIMEOUT seconds pass. Return its value."
  (loop with deadline = (+ (get-internal-real-time)
                           (* timeout internal-time-units-per-second))
        for value = (funcall thunk)
        until (or value (> (get-internal-real-time) deadline))
        do (sleep interval)
        finally (return value)))

(defmacro is-eventually (form &rest reason-args)
  "Check that FORM becomes true before WAIT-FOR times out. REASON-ARGS are
IS-TRUE's."
  `(is-true (wait-for (lambda () ,form)) ,@reason-args))

;;; A headless river: no window on the desktop, and its own Wayland socket,
;;; which the init command writes to a file.

(defun launch-headless-river (socket-file log-file)
  (uiop:launch-program
   (list "env" "-u" "WAYLAND_DISPLAY" "-u" "DISPLAY"
         "WLR_BACKENDS=headless" "WLR_RENDERER=pixman"
         "river" "-no-xwayland" "-log-level" "info"
         "-c" (format nil "printf %s \"$WAYLAND_DISPLAY\" > '~A'"
                      (uiop:native-namestring socket-file)))
   :output log-file :error-output :output :if-output-exists :supersede))

(defun call-with-headless-river (function)
  "Call FUNCTION with the Wayland display name of a fresh headless river."
  (uiop:with-temporary-file (:pathname socket-file)
    (let* ((log-file (uiop:tmpize-pathname
                      (uiop:merge-pathnames* "orrery-river.log" (uiop:temporary-directory))))
           (river (launch-headless-river socket-file log-file)))
      (unwind-protect
           (let ((display (wait-for (lambda ()
                                      (let ((name (uiop:read-file-string socket-file)))
                                        (and (plusp (length name)) name))))))
             (unless display
               (error "Headless river did not start; see ~A" log-file))
             (funcall function display))
        (uiop:terminate-process river)
        (uiop:wait-process river)))))

(defmacro with-headless-river ((display) &body body)
  `(call-with-headless-river (lambda (,display) ,@body)))

(defmacro with-orrery ((display) &body body)
  "Run BODY with orrery managing DISPLAY."
  `(progn
     (start :display ,display)
     (unwind-protect (progn ,@body)
       (stop))))

;;; Tests that bind keys change the global *ROOT-KEYMAP*; this puts it back.

(defmacro with-saved-root-keymap (&body body)
  "Run BODY, then restore the global value of *ROOT-KEYMAP* by a direct SETF.
Wrap it outside WITH-SESSION / WITH-HEADLESS-RIVER, so the restore happens
after orrery has stopped and no WM thread is reading the keymap."
  (let ((saved (gensym "SAVED")))
    `(let ((,saved (symbol-value '*root-keymap*)))
       (unwind-protect (progn ,@body)
         (setf (symbol-value '*root-keymap*) ,saved)))))

;;; A session: the two fixtures above, plus a temporary directory of our own
;;; for the files the test windows record what is typed into them.

(defvar *session-directory* nil
  "The temporary directory of the innermost WITH-SESSION body.")

(defun fresh-session-directory ()
  "A new, empty temporary directory, named uniquely for the moment."
  (ensure-directories-exist
   (merge-pathnames (format nil "orrery-session-~D-~D/"
                            (get-universal-time) (random 1000000))
                    (uiop:temporary-directory))))

(defun call-with-session (function)
  "Call FUNCTION with the display name of a fresh headless river that orrery
manages, and a fresh temporary *SESSION-DIRECTORY*, deleted afterwards."
  (with-headless-river (display)
    (with-orrery (display)
      (let ((*session-directory* (fresh-session-directory)))
        (unwind-protect (funcall function display)
          (uiop:delete-directory-tree *session-directory*
                                      :validate t :if-does-not-exist :ignore))))))

(defmacro with-session ((&optional display) &body body)
  "Run BODY as CALL-WITH-SESSION describes, with DISPLAY, when given, bound to
the display name."
  (let ((variable (or display (gensym "DISPLAY"))))
    `(call-with-session (lambda (,variable)
                          ,@(unless display `((declare (ignore ,variable))))
                          ,@body))))

(defmacro in-wm (&body body)
  "Run BODY on the WM thread, inside a manage sequence."
  `(call-in-wm (lambda () ,@body)))

;;; Typing keys: wtype uploads a one-level keymap and injects the events.

(defparameter *wtype-modifier-names*
  '(("Super" . "logo") ("Ctrl" . "ctrl") ("Alt" . "alt") ("Shift" . "shift"))
  "orrery's modifier names, and the names wtype takes for them.")

(defun wtype-arguments (key-string)
  "The wtype arguments for KEY-STRING, after the program name itself."
  (let* ((tokens (uiop:split-string key-string :separator "+"))
         (modifiers (mapcar (lambda (name)
                              (or (cdr (assoc name *wtype-modifier-names*
                                              :test #'string=))
                                  (error "wtype has no modifier ~S (in ~S)."
                                         name key-string)))
                            (butlast tokens))))
    (append (loop for modifier in modifiers collect "-M" collect modifier)
            (list "-k" (car (last tokens)))
            (loop for modifier in (reverse modifiers)
                  collect "-m" collect modifier))))

(defun press (display key-string)
  "Type KEY-STRING, such as \"Super+Shift+q\", into DISPLAY with wtype.

Each wtype run is a new virtual keyboard, and river drops about one first key
in three when it arrives at once; waiting 100 ms first (-s 100) lost none in
40 runs."
  (uiop:run-program (append (list "env" (format nil "WAYLAND_DISPLAY=~A" display)
                                  "wtype" "-s" "100")
                            (wtype-arguments key-string))
                    :output :string :error-output :string))

;;; The WM's windows and its primary seat, read on the WM thread.

(defun window-count ()
  "How many windows the WM manages."
  (in-wm (length (wm-windows *wm*))))

(defun current-tree ()
  "The current cell's tree, read on the WM thread."
  (in-wm (cell-tree (current-cell))))

(defun current-plan ()
  "The current cell's stored plan, read on the WM thread."
  (in-wm (cell-plan (current-cell))))

(defun tree-window-count ()
  "How many windows the current cell's tree holds."
  (length (tree-windows (current-tree))))

(defun spawn-windows (count)
  "Spawn COUNT foot windows and wait until the current cell's tree holds that
many more; fail the test run if they do not all arrive."
  (let ((target (+ (tree-window-count) count)))
    (loop repeat count do (spawn "foot"))
    (unless (wait-for (lambda () (>= (tree-window-count) target)))
      (error "Expected ~D window~:P in the tree, found ~D."
             target (tree-window-count)))))

(defun plan-sizes-reported-p ()
  "True when the stored plan has window entries, every entry has a positive
area, and every window has reported the size its entry gives it."
  (in-wm (let ((windows (plan-windows (current-plan))))
           (and windows
                (every (lambda (entry)
                         (let ((rect (placement-rect (cdr entry)))
                               (window (car entry)))
                           (and (plusp (rect-width rect))
                                (plusp (rect-height rect))
                                (= (rect-width rect) (window-width window))
                                (= (rect-height rect) (window-height window)))))
                       windows)))))

(defun await-plan-sizes ()
  "Wait until the windows' reported sizes equal the stored plan's."
  (is-eventually (plan-sizes-reported-p)
                 "windows never reported the planned sizes"))

(defun plan-sizes (plan &key (key #'window-proxy))
  "The size PLAN gives each window: ((proxy width height) ...) in plan order.
KEY names each window in the result; by default its proxy."
  (loop for (window . placed) in (plan-windows plan)
        for rect = (placement-rect placed)
        collect (list (funcall key window) (rect-width rect) (rect-height rect))))

(defun sizes-under (tree area rule)
  "The sizes TREE's windows get in AREA with RULE at its root, as PLAN-SIZES
gives them. Pure: it reads nothing from the WM. It evaluates with an empty
focus history and is meant for flat trees; overlay or nested trees can differ
from what arrange computes."
  (plan-sizes (evaluate (tree-set-rule tree :root rule) area '() (make-style))))

;;; Tree literals over real windows: a named-tree form whose symbols stand
;;; for windows, or for their proxies when predicting sizes. LEAVES is an
;;; alist of (symbol . leaf).

(defun leaf (name leaves)
  "The leaf LEAVES gives NAME."
  (cdr (assoc name leaves)))

(defun literal-tree (form leaves)
  "The tree the literal FORM builds, each symbol LEAVES names replaced by its
leaf."
  (tree-of (sublis leaves form)))

(defun install-tree (form leaves)
  "Make the current cell's tree the literal FORM over LEAVES, windows. On the
WM thread, once every window LEAVES names is adopted: adoption would insert a
window the literal holds a second time."
  (edit-tree (current-cell) (constantly (literal-tree form leaves))))

(defun literal-sizes (form leaves area)
  "The sizes ((leaf width height) ...) the literal FORM over LEAVES gives each
leaf in AREA. Pure: an empty focus history, so meant for trees without an
overlay, as SIZES-UNDER."
  (plan-sizes (evaluate (literal-tree form leaves) area '() (make-style))
              :key #'identity))

(defun leaf-proxies (leaves)
  "LEAVES, windows, with each window replaced by its proxy, as the observer
keys sizes."
  (loop for (name . window) in leaves collect (cons name (window-proxy window))))

(defun wm-alive-p ()
  "True while orrery is running and river has not finished with it. Reads a
flag only: it asks for no manage sequence.

A protocol error signals outside DISPATCH-WAYLAND-EVENT, with no SKIP-EVENT
restart, so under `just integration` (debugger disabled) it ends the process.
The process surviving is the real witness; in a REPL this flag alone would not
show it."
  (let ((wm *wm*))
    (and wm (not (wm-finished-p wm)))))

;;; A passive observer of river's events, for tests that must see what REFRESH
;;; alone causes (RV-007 F-4). IN-WM sends manage_dirty, the same request as
;;; REFRESH, so a test that polls through it re-arranges the windows itself.
;;; The observer instead records, on the WM thread and after orrery's own
;;; handler, each size river reports and each manage sequence that finishes.
;;; The test thread reads the record under its lock, which asks river for
;;; nothing. The methods stay defined but record only while an observer is
;;; installed.

(defstruct (observer (:constructor make-observer ()))
  (lock (sb-thread:make-mutex :name "orrery test observer"))
  (sizes (make-hash-table :test 'eq))   ; window proxy -> (width height), latest
  (manage-count 0))                     ; manage sequences finished

(defvar *observer* nil
  "The installed observer, or NIL. Set globally, not bound: the WM thread
reads it.")

(defun call-observing (observer function)
  "Call FUNCTION with OBSERVER's lock held and OBSERVER as its argument; do
nothing when OBSERVER is NIL."
  (when observer
    (sb-thread:with-mutex ((observer-lock observer))
      (funcall function observer))))

(defmethod rwm:river-window-v1-dimensions :after ((proxy rwm:river-window-v1) width height)
  (call-observing *observer*
                  (lambda (observer)
                    (setf (gethash proxy (observer-sizes observer)) (list width height)))))

(defmethod rwm:river-window-manager-v1-manage-start :after
    ((manager rwm:river-window-manager-v1))
  ;; After orrery's method, which has sent manage_finish: the sequence is over.
  ;; A sequence an error ended early (skip-event) is not counted.
  (call-observing *observer* (lambda (observer) (incf (observer-manage-count observer)))))

(defmacro with-observer (&body body)
  "Run BODY with a fresh observer installed; uninstall it afterwards."
  `(progn
     (setf *observer* (make-observer))
     (unwind-protect (progn ,@body)
       (setf *observer* nil))))

(defun observed (function)
  "FUNCTION called on the installed observer, under its lock."
  (call-observing (or *observer* (error "No observer is installed.")) function))

(defun observed-sizes-p (expected)
  "True when the latest size river reported for each (proxy width height) of
EXPECTED is that width and height."
  (observed (lambda (observer)
              (every (lambda (entry)
                       (equal (rest entry)
                              (gethash (first entry) (observer-sizes observer))))
                     expected))))

(defun await-observed-sizes (expected)
  "Wait passively until OBSERVED-SIZES-P holds for EXPECTED; true if it did."
  (wait-for (lambda () (observed-sizes-p expected))))

(defun await-new-proxy (known)
  "Wait passively until river reports a size for a window proxy not among
KNOWN; return that proxy, or NIL if none came."
  (wait-for (lambda ()
              (observed (lambda (observer)
                          (loop for proxy being the hash-keys of (observer-sizes observer)
                                unless (member proxy known) return proxy))))))

(defun observed-manage-count ()
  "How many manage sequences have finished since the observer was installed."
  (observed #'observer-manage-count))

(defparameter *manage-quiet* 0.25
  "Seconds without a finished manage sequence that count as the WM being quiet.")

(defun await-manage-quiet (count &key (quiet *manage-quiet*))
  "Wait passively until more than COUNT manage sequences have finished and
then none for QUIET seconds; true if that happened before WAIT-FOR's timeout."
  (let ((last -1))
    (wait-for (lambda ()
                (let ((now (observed-manage-count)))
                  (prog1 (and (> now count) (= now last))
                    (setf last now))))
              :interval quiet)))

(defun call-in-wm-settled (function)
  "Call FUNCTION as CALL-IN-WM does, then wait passively until the WM is
quiet, and return FUNCTION's values. Needs an observer.

The last IN-WM before an F-4 step needs this. IN-WM returns once its thunk
ran, but the same manage sequence then runs ARRANGE: a rule redefined at once
could be used by that sequence, and a test would pass without REFRESH. Waiting
for that sequence to finish is not quite enough either: when river started
the sequence for its own reasons, the manage_dirty CALL-IN-WM sent asks for
one more. So wait until a sequence after the thunk's count has finished and
then none for a while."
  (destructuring-bind (count . values)
      (call-in-wm (lambda ()
                    (cons (observed-manage-count)
                          (multiple-value-list (funcall function)))))
    (unless (await-manage-quiet count)
      (error "The WM never went quiet after ~D manage sequences." count))
    (values-list values)))

(defmacro in-wm-settled (&body body)
  "Run BODY on the WM thread as IN-WM does; return once the WM is quiet. See
CALL-IN-WM-SETTLED."
  `(call-in-wm-settled (lambda () ,@body)))

;;; Skipping WM-thread errors. `just integration` runs SBCL with the debugger
;;; disabled, so an error nothing handles on the WM thread ends the process.
;;; While installed, this debugger hook takes every such error that arose in
;;; an event handler, records it and invokes river.lisp's SKIP-EVENT restart,
;;; as a user at the debugger would. It skips every error, not only an
;;; expected one (RV-009 F-2), so a test asserts on what was recorded. Errors
;;; with no SKIP-EVENT restart in reach go to the previous hook.

(defvar *skipped-errors* nil
  "While errors are being skipped: (lock . conditions), newest first.")

(defun skipping-debugger-hook (previous)
  "A debugger hook that skips and records an event handler's error, else
calls PREVIOUS, if any."
  (lambda (condition hook)
    (let ((restart (find-restart 'orrery.river::skip-event condition))
          (record *skipped-errors*))
      (cond ((and restart record)
             (sb-thread:with-mutex ((car record))
               (push condition (cdr record)))
             (invoke-restart restart))
            (previous (funcall previous condition hook))))))

(defmacro with-skipped-wm-errors (&body body)
  "Run BODY skipping and recording every error in a WM-thread event handler.
Wrap it outside WITH-SESSION, so errors while orrery stops are skipped too."
  (let ((previous (gensym "PREVIOUS")))
    `(let ((,previous sb-ext:*invoke-debugger-hook*))
       (setf *skipped-errors* (cons (sb-thread:make-mutex :name "orrery skipped errors") '())
             sb-ext:*invoke-debugger-hook* (skipping-debugger-hook ,previous))
       (unwind-protect (progn ,@body)
         (setf sb-ext:*invoke-debugger-hook* ,previous
               *skipped-errors* nil)))))

(defun skipped-errors ()
  "The conditions skipped so far, oldest first."
  (let ((record (or *skipped-errors* (error "WM errors are not being skipped."))))
    (sb-thread:with-mutex ((car record))
      (reverse (cdr record)))))

(defun wait-for-seat ()
  "Wait until the WM has a seat; fail the test if none arrives."
  (is-eventually (in-wm (current-seat)) "river announced no seat"))

(defun current-seat-proxy ()
  "The proxy of the primary seat."
  (in-wm (seat-proxy (current-seat))))

(defun press-and-await-focus-change (display key-string)
  "Press KEY-STRING, then wait until the primary seat's focus is another
window, so text typed next goes to it. River applies the focus after orrery
decides it."
  (let ((before (in-wm (seat-focus (current-seat)))))
    (press display key-string)
    (is-eventually (let ((now (in-wm (seat-focus (current-seat)))))
                     (and now (not (eq now before))))
                   "~A never moved the focus from ~S" key-string before)))

;;; Binding objects: the river-xkb-binding-v1 proxies a seat holds per key.

(defun seat-binding (key-string)
  "The river-xkb-binding-v1 the current seat holds for KEY-STRING, or NIL."
  (in-wm (let ((seat (current-seat)))
           (and seat (gethash (parse-key key-string) (seat-bindings seat))))))

(defun seat-binding-count ()
  "How many binding objects the current seat holds, or NIL without a seat."
  (in-wm (let ((seat (current-seat)))
           (and seat (hash-table-count (seat-bindings seat))))))

(defun binding-object-p (object)
  "True when OBJECT is a river-xkb-binding-v1 proxy."
  (typep object 'xkb-bindings:river-xkb-binding-v1))

(defun bind-and-wait (key-string command)
  "Bind KEY-STRING to COMMAND and wait until the seat holds its binding object."
  (bind key-string command)
  (is-eventually (binding-object-p (seat-binding key-string))
                 "no binding object for ~A after bind, got ~S"
                 key-string (seat-binding key-string)))

;;; Recording windows: a foot running cat, with a file of its own, so a test
;;; can see from the client side which window river gave the keyboard to.

(defvar *recording-windows* 0
  "How many recording windows this image has made, for unique file names.")

(defun spawn-recording-window ()
  "Spawn a foot running cat > FILE and wait until the current cell's tree holds
its window. Return FILE, which gets typed text, and the window."
  (let ((file (merge-pathnames (format nil "window-~D.txt" (incf *recording-windows*))
                               *session-directory*))
        (before (tree-windows (current-tree))))
    (spawn (format nil "foot sh -c ~A"
                   (uiop:escape-shell-token
                    (format nil "cat > ~A"
                            (uiop:escape-shell-token
                             (uiop:native-namestring file))))))
    (values file
            (or (wait-for (lambda ()
                            (find-if-not (lambda (window) (member window before))
                                         (tree-windows (current-tree)))))
                (error "No recording window appeared: the tree still holds ~D window~:P."
                       (length before))))))

(defun typed-text (file)
  "What has been typed into FILE so far, or \"\" when there is no file yet."
  (if (probe-file file) (uiop:read-file-string file) ""))

(defun type-line (display key)
  "Press KEY, then Return, so a recording window writes the line to its file."
  (press display key)
  (press display "Return"))

(defun await-text (file text)
  "Wait until FILE contains TEXT; fail the test if it never does."
  (is-eventually (search text (typed-text file))
                 "~S never reached the file, which holds ~S" text (typed-text file)))

;;; Recording commands: test commands that note each run, so a binding test
;;; can see a press reach orrery. RECORD-SEAT notes into one list; the others
;;; note into MARKS. Both are WM thread only.

(defvar *recorded-seats* '()
  "Proxies of the seats RECORD-SEAT ran for, newest first.")

(defvar *marks* '()
  "What RECORD-OTHER and RECORD-CONTEXT noted, newest first.")

(defun record-seat ()
  "A command for tests: record the proxy of the seat it runs for."
  (push (seat-proxy *seat*) *recorded-seats*))

(defun record-other ()
  "A command for tests, other than RECORD-SEAT: note that it ran."
  (push :other *marks*))

(defun record-context ()
  "A command for tests: note the thread it ran on and the proxy of *SEAT*."
  (push (list :context sb-thread:*current-thread* (and *seat* (seat-proxy *seat*)))
        *marks*))

(defun fail-command ()
  "A command for tests that signals an error."
  (error "orrery test: this command always fails"))

(defun recorded-seats ()
  "The seat proxies RECORD-SEAT has recorded, oldest first."
  (in-wm (reverse *recorded-seats*)))

(defun marks ()
  "What RECORD-OTHER and RECORD-CONTEXT noted, oldest first."
  (in-wm (reverse *marks*)))

(defmacro with-recordings (&body body)
  "Run BODY with nothing recorded by any recording command. Inside WITH-SESSION."
  `(progn (in-wm (setf *recorded-seats* '() *marks* '()))
          ,@body))

(defun await-recorded (count)
  "Wait until RECORD-SEAT has recorded COUNT times; true if it did."
  (wait-for (lambda () (= count (length (recorded-seats))))))

(defun await-marks (count)
  "Wait until the other recording commands have noted COUNT times."
  (wait-for (lambda () (= count (length (marks))))))
