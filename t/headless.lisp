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

(defmacro with-session ((display) &body body)
  "Run BODY with DISPLAY bound as CALL-WITH-SESSION describes."
  `(call-with-session (lambda (,display) ,@body)))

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

(defun tree-window-count ()
  "How many windows the current cell's tree holds."
  (in-wm (length (tree-windows (cell-tree (current-cell *wm*))))))

(defun spawn-windows (count)
  "Spawn COUNT foot windows and wait until the current cell's tree holds that
many more; fail the test run if they do not all arrive."
  (let ((target (+ (tree-window-count) count)))
    (loop repeat count do (spawn "foot"))
    (unless (wait-for (lambda () (>= (tree-window-count) target)))
      (error "Expected ~D window~:P in the tree, found ~D."
             target (tree-window-count)))))

(defun plan-sizes-reported-p ()
  "True when the stored plan is not empty, every entry has a positive area, and
every window has reported the size its entry gives it."
  (in-wm (let ((plan (cell-plan (current-cell *wm*))))
           (and plan
                (every (lambda (entry)
                         (let ((rect (placement-rect (cdr entry)))
                               (window (car entry)))
                           (and (plusp (rect-width rect))
                                (plusp (rect-height rect))
                                (= (rect-width rect) (window-width window))
                                (= (rect-height rect) (window-height window)))))
                       plan)))))

(defun await-plan-sizes ()
  "Wait until the windows' reported sizes equal the stored plan's."
  (is-eventually (plan-sizes-reported-p)
                 "windows never reported the planned sizes"))

(defun wait-for-seat ()
  "Wait until the WM has a seat; fail the test if none arrives."
  (is-eventually (in-wm (current-seat)) "river announced no seat"))

(defun current-seat-proxy ()
  "The proxy of the primary seat."
  (in-wm (seat-proxy (current-seat))))

(defun primary-focus ()
  "The window the primary seat holds focus on, or NIL."
  (in-wm (let ((seat (current-seat))) (and seat (seat-focus seat)))))

(defun press-and-await-focus-change (display key-string)
  "Press KEY-STRING, then wait until the primary seat's focus is another
window, so text typed next goes to it. River applies the focus after orrery
decides it."
  (let ((before (primary-focus)))
    (press display key-string)
    (is-eventually (let ((now (primary-focus))) (and now (not (eq now before))))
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
  "Spawn a foot running cat > FILE, and return FILE, which gets typed text."
  (let ((file (merge-pathnames (format nil "window-~D.txt" (incf *recording-windows*))
                               *session-directory*))
        (before (window-count)))
    (spawn (format nil "foot sh -c ~A"
                   (uiop:escape-shell-token
                    (format nil "cat > ~A"
                            (uiop:escape-shell-token
                             (uiop:native-namestring file))))))
    (unless (wait-for (lambda () (> (window-count) before)))
      (error "No recording window appeared: the WM still reports ~D window~:P."
             before))
    file))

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
