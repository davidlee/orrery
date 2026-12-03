(in-package #:orrery/tests)

;;; A headless river to drive orrery against: no window on the desktop, and
;;; its own Wayland socket, which the init command writes to a file.

(defun wait-for (thunk &key (timeout 10) (interval 0.05))
  "Call THUNK until it returns true or TIMEOUT seconds pass. Return its value."
  (loop with deadline = (+ (get-internal-real-time)
                           (* timeout internal-time-units-per-second))
        for value = (funcall thunk)
        until (or value (> (get-internal-real-time) deadline))
        do (sleep interval)
        finally (return value)))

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

;;; Recording windows: a foot running cat, with a file of its own, so a test
;;; can see from the client side which window river gave the keyboard to.

(defvar *recording-windows* 0
  "How many recording windows this image has made, for unique file names.")

(defun spawn-recording-window ()
  "Spawn a foot running cat > FILE, and return FILE, which gets typed text."
  (let ((file (merge-pathnames (format nil "window-~D.txt" (incf *recording-windows*))
                               *session-directory*))
        (before (in-wm (length (wm-windows *wm*)))))
    (spawn (format nil "foot sh -c ~A"
                   (uiop:escape-shell-token
                    (format nil "cat > ~A"
                            (uiop:escape-shell-token
                             (uiop:native-namestring file))))))
    (unless (wait-for (lambda () (> (in-wm (length (wm-windows *wm*))) before)))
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

;;; The recording command: a test command that notes which seat it ran for,
;;; so a binding test can see a press reach orrery.

(defvar *recorded-seats* '()
  "Proxies of the seats RECORD-SEAT ran for, newest first. WM thread only.")

(defun record-seat ()
  "A command for tests: record the proxy of the seat it runs for."
  (push (seat-proxy *seat*) *recorded-seats*))

(defun recorded-seats ()
  "The seat proxies RECORD-SEAT has recorded, oldest first."
  (in-wm (reverse *recorded-seats*)))

(defmacro with-recording (&body body)
  "Run BODY with no recordings yet. Use inside WITH-SESSION."
  `(progn (in-wm (setf *recorded-seats* '()))
          ,@body))
