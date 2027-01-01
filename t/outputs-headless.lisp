;;;; Two displays on a real river (SL-058). What only river shows (STD-005): it
;;;; names a wl_output for each of its outputs, that wl_output describes itself,
;;;; and a display switched off is removed and, switched on, announced and
;;;; described again; what clients are told as displays come and go, and what is
;;;; drawn where.

(in-package #:orrery/tests)

(def-suite* outputs-headless :in :integration)

(defun identified-outputs ()
  "(connector description) of each output the WM has identified, sorted by
connector."
  (in-wm (sort (loop for output in (wm-outputs *wm*)
                     for identity = (output-identity output)
                     when identity
                       collect (list (display-identity-connector identity)
                                     (display-identity-description identity)))
               #'string< :key #'first)))

(test two-displays-are-identified-and-one-switched-off-and-on-is-identified-again
  (with-headless-river (display :outputs 2)
    (with-orrery (display)
      (is-eventually (= 2 (length (identified-outputs)))
                     "river's two outputs were not both identified")
      (let ((both (identified-outputs)))
        (destructuring-bind ((one one-description) (other other-description)) both
          (is (string/= one other))
          (is-true (and one-description other-description))
          (switch-output display one nil)
          (is-eventually (= 1 (length (in-wm (wm-outputs *wm*))))
                         "the output switched off stayed")
          (switch-output display one t)
          (is-eventually (equal both (identified-outputs))
                         "the output switched on was not identified again"))))))

(test an-outside-program-runs-on-no-display-but-the-test-s-own
  (let ((*inherited-display* "wayland-7"))
    (dolist (display (list nil "" "wayland-7"
                           (format nil "~A/wayland-7" (uiop:getenv "XDG_RUNTIME_DIR"))))
      (signals error (tool-command display "wlr-randr")))
    (is (equal '("env" "WAYLAND_DISPLAY=/tmp/other/wayland-7" "grim")
               (tool-command "/tmp/other/wayland-7" "grim")))))

;;; Two displays side by side, HEADLESS-1 at the left at 1280x720 and HEADLESS-2,
;;; smaller, at the right of it, so that a size tells which one it is for.

(defparameter *places-of-two*
  '(("HEADLESS-1" (0 0 1280 720)) ("HEADLESS-2" (1280 0 1000 600)))
  "Where a window alone on each display is, the left one's first.")

(defun place-displays (display &rest before)
  "Run wlr-randr on DISPLAY with BEFORE, its arguments, then those that put the
two displays where and as they belong."
  (apply #'wlr-randr display
         (append before
                 '("--output" "HEADLESS-1" "--pos" "0,0"
                   "--output" "HEADLESS-2" "--pos" "1280,0" "--custom-mode" "1000x600"))))

(defmacro with-two-displays ((display) &body body)
  "Run BODY with DISPLAY that of a river with the two displays, an observer
installed and a rule that shares a display among its windows."
  `(with-saved-values (*default-rule*)
     (setf *default-rule* 'share-h)
     (with-headless-river (,display :outputs 2)
       (place-displays ,display)
       (with-observer ,@body))))

(defun connected-displays ()
  "The connectors of the WM's connected displays, sorted."
  (in-wm (sort (loop for monitor in (wm-monitors *wm*)
                     when (monitor-output monitor)
                       collect (monitor-connector monitor))
               #'string<)))

(defun await-displays ()
  (is-eventually (equal '("HEADLESS-1" "HEADLESS-2") (connected-displays))
                 "river's two displays were not both matched"))

(defun focus-display (connector)
  (in-wm (focus-monitor (current-seat) (monitor-on *wm* connector))))

(defun open-window-on (connector &optional (command "foot"))
  "Give the keyboard to the display on CONNECTOR, open a window by COMMAND
there and answer it."
  (focus-display connector)
  (let ((before (in-wm (wm-windows *wm*))))
    (spawn-windows 1 command)
    (first (set-difference (in-wm (wm-windows *wm*)) before))))

(defun open-one-on-each ()
  "A window on each display, the left one first."
  (mapcar #'open-window-on '("HEADLESS-1" "HEADLESS-2")))

(defun window-place (window)
  "(connector rect) of the connected display whose plan places WINDOW, or NIL.
On the WM thread."
  (loop for monitor in (wm-monitors *wm*)
        for placement = (and (monitor-output monitor)
                             (plan-placement
                              (cell-plan (context-cell (monitor-context monitor) monitor))
                              window))
        when placement
          return (list (monitor-connector monitor)
                       (rect-form (placement-rect placement)))))

(defun window-places (windows)
  (in-wm (mapcar #'window-place windows)))

(defun placed-sizes (windows places)
  "Each of WINDOWS with the size its entry of PLACES gives it, as
OBSERVED-SIZES-P takes them."
  (loop for window in windows
        for (nil rect) in places
        collect (list* (window-proxy window) (cddr rect))))

(defun await-places (windows expected)
  "Wait until WINDOWS are placed as EXPECTED and their clients have those sizes."
  (is-eventually (equal expected (window-places windows))
                 "the windows are at ~S, not ~S" (window-places windows) expected)
  (is-true (await-observed-sizes (placed-sizes windows expected))
           "the clients never had the sizes of ~S" expected))

(defun proposed-sizes (proxy)
  "The (width height) of each proposal sent to PROXY since the request observer
was installed, oldest first."
  (loop for (nil sent-to width height)
          in (requests-named 'rwm:river-window-v1-propose-dimensions (observed-requests))
        when (eq sent-to proxy)
          collect (list width height)))

(defun told-sizes (window first)
  "The sizes WINDOW's client was told one after another, beginning from FIRST,
the one it had when the request observer was installed."
  (loop for (size . more) on (cons first (proposed-sizes (window-proxy window)))
        unless (equal size (first more))
          collect size))

(test two-displays-are-laid-out-from-the-start
  (with-two-displays (display)
    (with-orrery (display)
      (await-displays)
      (await-places (open-one-on-each) *places-of-two*))))

(test the-windows-of-a-display-switched-off-are-shown-on-the-other-and-go-back
  (with-two-displays (display)
    (with-orrery (display)
      (await-displays)
      (let ((windows (open-one-on-each)))
        (destructuring-bind (left right) windows
          (await-places windows *places-of-two*)
          (with-request-observer (rwm:river-window-v1)
            (switch-output display "HEADLESS-2" nil)
            (is-eventually (equal '(("HEADLESS-1" (640 720)) ("HEADLESS-1" (640 720)))
                                  (loop for (connector rect) in (window-places windows)
                                        collect (list connector (cddr rect))))
                           "the windows are at ~S" (window-places windows))
            (is-true (await-observed-sizes
                      (list (list (window-proxy left) 640 720)
                            (list (window-proxy right) 640 720))))
            (place-displays display "--output" "HEADLESS-2" "--on")
            (await-places windows *places-of-two*)
            (is (equal '((1280 720) (640 720) (1280 720))
                       (told-sizes left '(1280 720))))
            (is (equal '((1000 600) (640 720) (1000 600))
                       (told-sizes right '(1000 600))))))))))

(test no-window-is-lost-while-both-displays-are-off
  (with-two-displays (display)
    (with-orrery (display)
      (await-displays)
      (let ((windows (open-one-on-each)))
        (await-places windows *places-of-two*)
        (wlr-randr display "--output" "HEADLESS-1" "--off"
                   "--output" "HEADLESS-2" "--off")
        (is-eventually (null (in-wm (wm-outputs *wm*))) "an output stayed")
        ;; IN-WM runs inside a manage sequence: one with no output
        (is (equal '(nil 2) (in-wm (list (wm-outputs *wm*) (length (wm-windows *wm*))))))
        (place-displays display "--output" "HEADLESS-1" "--on" "--output" "HEADLESS-2" "--on")
        (await-places windows *places-of-two*)))))

(defun identified-places ()
  "The identifier and place of each of the WM's windows, sorted by identifier."
  (in-wm (sort (loop for window in (wm-windows *wm*)
                     collect (cons (window-identifier window) (window-place window)))
               #'string< :key #'car)))

(test a-restart-with-two-displays-tells-no-client-another-size
  (with-two-displays (display)
    (with-state-path (path)
      (let (recorded)
        (with-restored-orrery ((wm saver) display path)
          (release-restore-hold wm)
          (await-displays)
          (await-places (open-one-on-each) *places-of-two*)
          (setf recorded (identified-places))
          ;; AWAIT-FILE-STATE reads the file of one monitor only
          (let ((written (round-trip (in-wm (state-snapshot wm)))))
            (is-eventually (equalp written (file-state path))
                           "the file never came to hold the two windows")))
        (with-request-observer (rwm:river-window-v1)
          (with-restored-orrery ((wm saver) display path)
            (release-restore-hold wm)
            (is-eventually (and (not (wm-held-p wm)) (equal recorded (identified-places)))
                           "the windows are at ~S, not ~S" (identified-places) recorded)
            (is-true (await-idle-after 0) "the WM never went idle")
            (dolist (window (in-wm (wm-windows *wm*)))
              (destructuring-bind (connector (x y . size))
                  (rest (assoc (window-identifier window) recorded :test #'equal))
                (declare (ignore connector x y))
                (is (equal (list size)
                           (remove-duplicates (proposed-sizes (window-proxy window))
                                              :test #'equal)))))))))))

(test fullscreen-stays-while-the-other-display-is-used
  (with-two-displays (display)
    (with-orrery (display)
      (with-session-directory
        (await-displays)
        (let* ((full (open-window-on "HEADLESS-1"))
               (beside (open-window-on "HEADLESS-1")))
          (declare (ignore beside))
          (in-wm (focus-window full)
                 (toggle-fullscreen))
          (is-true (await-observed-sizes (list (list (window-proxy full) 1280 720)))
                   "the window never filled its display")
          (with-request-observer (rwm:river-window-v1)
            (focus-display "HEADLESS-2")
            (multiple-value-bind (file other) (spawn-recording-window)
              (is (equal "HEADLESS-2" (first (first (window-places (list other))))))
              (type-line display "a")
              (await-text file "a"))
            (is (equal '(:fullscreen)
                       (in-wm (list (car (window-informed-zoom full))))))
            (is (null (requests-named 'rwm:river-window-v1-exit-fullscreen
                                      (observed-requests))))
            (is (null (requests-named 'rwm:river-window-v1-inform-not-fullscreen
                                      (observed-requests))))
            (is (observed-sizes-p (list (list (window-proxy full) 1280 720))))))))))

(test a-client-sent-to-the-other-display-is-told-its-size-and-typed-to-there
  (with-two-displays (display)
    (with-orrery (display)
      (with-session-directory
        (await-displays)
        (focus-display "HEADLESS-1")
        (destructuring-bind ((stayed-file . stayed) (sent-file . sent))
            (spawn-recording-windows 2)
          (in-wm (move-to-output :next))
          (await-places (list stayed sent) *places-of-two*)
          ;; the keyboard stayed, on the window left there
          (type-line display "a")
          (await-text stayed-file "a")
          (is (equal "" (typed-text sent-file)))
          (in-wm (focus-output :next))
          ;; wtype's key goes where the keyboard is now
          (type-line display "b")
          (await-text sent-file "b")
          (is (not (search "b" (typed-text stayed-file)))))))))

;;; A float over the edge of its display

(defparameter *edge-colours*
  '(("content" #xff 0 #xff) ("ring" #xff 0 0) ("shadow" 0 0 #xff) ("title bar" #xff #xff 0))
  "What each part of the float of the test below is drawn in: nothing else is.")

(defun edge-style ()
  (make-style :title-bars t :bar-height 40 :bar-focused '(#xffff00ff #x000000ff)
              :rings (list (make-ring :width 12 :reserved-p nil
                                      :focused "#ff0000" :unfocused "#ff0000"))
              :float-shadow '((20 30) "#0000ff")))

(test a-float-over-the-edge-is-cut-there
  ;; The float starts three quarters of the way across the left display, half a
  ;; display wide: a quarter of it would lie on the right one.
  (with-two-displays (display)
    (with-orrery (display :style (edge-style))
      (await-displays)
      (let ((window (open-window-on "HEADLESS-1"
                                    "foot -o colors-dark.background=ff00ff sh -c 'sleep 60'")))
        (in-wm (orrery.wm::remember-box window (rect 3/4 1/4 1/2 1/2))
               (focus-window window)
               (toggle-floating))
        (is-true (await-observed-sizes (list (list (window-proxy window) 640 360)))
                 "the window was never floated at its box")
        (is-true (await-idle-after 0) "the WM never went idle")
        (let ((picture nil))
          (flet ((count-of (colour &rest columns)
                   (apply #'colour-count picture colour columns)))
            (is-true (wait-for (lambda ()
                                 (setf picture (capture display))
                                 (loop for (nil . colour) in *edge-colours*
                                       always (plusp (count-of colour :to 1280))))))
            (loop for (part . colour) in *edge-colours*
                  do (is (plusp (count-of colour :to 1280)) "no ~A on its own display" part)
                     (is (zerop (count-of colour :from 1280))
                         "~D pixels of ~A on the other display"
                         (count-of colour :from 1280) part))))))))
