(in-package #:orrery/tests)

;;; Contexts on a real compositor (design § Verification → Tier 4): a switch
;;; hides the outgoing windows and shows the incoming ones, an empty context
;;; takes the keyboard from every client, and orrery's share of REQ-023's
;;; interval for a switch is under 50 ms at the 95th percentile, with two
;;; negative controls (RV-040 F-5). The timestamps and the matching of a switch's
;;; render are in t/headless.lisp. Every key and layout here is the test's own.

(def-suite* context-headless :in :integration)

;;; Commands the tests bind in place of, or beside, the shipped ones.

(defun to-first-context ()
  "Switch to the first context of the sequence: the way back, as NEXT-CONTEXT
does not wrap."
  (switch-context 1))

(defun slow-next-context ()
  "A NEXT-CONTEXT that sleeps 60 ms first: the slow negative control."
  (sleep 0.06)
  (next-context))

(defun no-op-command ()
  "A NEXT-CONTEXT that does nothing: the no-op negative control."
  nil)

;;; A session with the test's own keys, and windows placed in contexts.

(defun call-with-saving-session (function &key (style (make-style)))
  "Call FUNCTION with the display of a fresh session like CALL-WITH-SESSION's,
but started as main starts orrery: through START-RESTORED, so a saver
subscribed at the production delay watches the run. The hold is released at
once. Before the stop, check the saver wrote a state file."
  (with-headless-river (display)
    (with-state-path (path)
      (call-with-started-orrery
       (lambda () (start-restored path *saved-session* :display display))
       (lambda (wm saver)
         (declare (ignore saver))
         (release-restore-hold wm)
         (multiple-value-prog1 (with-session-directory (funcall function display))
           (is-true (wait-for (lambda () (file-state-form path)) :timeout 5)
                    "the saver wrote no state file while the session ran")))
       :style style))))

(defun call-with-bound-session (keys style function
                                &key (session #'call-with-session))
  "Call FUNCTION with the display of a fresh session under STYLE whose root
keymap binds KEYS, a list of alternating key strings and commands, once the
seat holds a binding object for each. *NEW-WINDOW-POLICY* is set to the test's
own value for the run. SESSION, called as (SESSION function :style style),
makes the session."
  (with-saved-values (*new-window-policy*)
    (setf *new-window-policy* :after-focused)
    (with-test-switcher (:root (apply #'test-keymap keys))
      (funcall session
               (lambda (display)
                 (wait-for-seat)
                 (loop for (key) on keys by #'cddr do (await-binding key))
                 (funcall function display))
               :style style))))

(defun populate-contexts (counts)
  "Fill the contexts 1, 2, ... of the session, one per element of COUNTS, with
that many foot windows, laid side by side in a flat root of their own. Return
the windows of each context, in order: the test's own record of the placement.
Leaves the last context current."
  (loop for count in counts
        for position from 1
        collect (progn
                  (in-wm (switch-context position))
                  (spawn-windows count)
                  (let* ((windows (in-wm (tree-windows (current-tree))))
                         (names (loop for window in windows collect (make-symbol "WINDOW"))))
                    (in-wm (install-tree (list* 'share-h '() names) (mapcar #'cons names windows)))
                    (await-plan-sizes)
                    windows))))

(defun window-proxies (windows)
  "The proxies of WINDOWS, which river's requests name."
  (in-wm (mapcar #'window-proxy windows)))

(defmacro observing-windows (&body body)
  "Run BODY with the requests of the windows and the window manager recorded."
  `(with-request-observer (rwm:river-window-v1 rwm:river-window-manager-v1)
     ,@body))

;;; Floats and pins in a box centred on the output.

(defun centre-box (window)
  "On the WM thread: have WINDOW float next in *FLOAT-BOX*, centred on the output."
  (orrery.wm::remember-box window (apply #'rect *float-box*)))

(defun float-centred (window)
  "On the WM thread: float WINDOW in the current context, centred."
  (centre-box window)
  (toggle-floating-in-context *wm* (current-seat) (list window) (current-context)))

(defun pin-centred (window)
  "On the WM thread: pin WINDOW (PIN-WINDOW), in a centred box."
  (centre-box window)
  (pin-window window))

;;; A switch.

(defun hops (next-key next-binding return-key return-binding proxies)
  "The steps of one pass over PROXIES, the proxies of each context in order: NEXT-KEY
from each context to the one after, timed, then RETURN-KEY back to the first,
untimed. For MEASURE-SWITCHES."
  (append (loop for (outgoing incoming) on proxies
                while incoming
                collect (list next-key next-binding incoming outgoing t))
          (list (list return-key return-binding (first proxies) (car (last proxies)) nil))))

(test switch-hides-outgoing-shows-incoming
  "A real switch from context 1 to context 2, which holds one window of context
1 as well: the render shows exactly context 2's windows and hides context 1's
others, and a window in both is never hidden."
  (call-with-bound-session
   '("F5" next-context) (make-style)
   (lambda (display)
     (destructuring-bind (context-1 context-2) (populate-contexts '(3 3))
       (let ((shared (first context-1)))
         (in-wm (attach-window shared 2))
         (await-plan-sizes)
         (in-wm (switch-context 1))
         (await-plan-sizes)
         (let ((outgoing (window-proxies context-1))
               (incoming (window-proxies (cons shared context-2))))
           (observing-windows
             (multiple-value-bind (samples failure)
                 (measure-switches display
                                   (list (list "F5" (seat-binding "F5") incoming outgoing t)))
               (is (null failure) "~A" failure)
               (is (= 1 (length samples)) "the switch gave ~S" samples))))
         (is-true (wm-alive-p) "river ended the session"))))))

(defun check-empty-context-takes-the-keyboard (leave)
  "Type into a recording window, leave its context for an empty one with the
command LEAVE, type, come back and type: check the window gets the text typed
before and after, not what was typed in between. The text after proves keys were
delivered at all."
  (call-with-bound-session
   (list "F5" leave "F6" 'previous-context) (make-style)
   (lambda (display)
     (multiple-value-bind (file window) (spawn-recording-window)
       (flet ((focused () (in-wm (seat-focus (current-seat) (presented-cell)))))
         (is-eventually (eq window (focused)) "the window never took the focus")
         (type-line display "a")
         (await-text file "a")
         (press display "F5")
         (is-eventually (null (focused)) "the empty context left a window focused")
         (type-line display "b")
         (press display "F6")
         (is-eventually (eq window (focused)) "the window never got the focus back")
         (type-line display "c")
         (await-text file "c")
         (is (null (search "b" (typed-text file)))
             "the window got the text typed in the empty context: ~S"
             (typed-text file)))))))

(test empty-context-takes-the-keyboard
  "Keys typed while the current context is empty reach no client."
  (check-empty-context-takes-the-keyboard 'next-context))

(defun refocus-and-next-context ()
  "Focus the focused window again, as a command that names it does, then
NEXT-CONTEXT: both in one manage sequence."
  (let ((seat (current-seat)))
    (take-focus seat (seat-focus seat (presented-cell)))
    (next-context)))

(test a-refocused-window-loses-the-keyboard-to-an-empty-context
  "As EMPTY-CONTEXT-TAKES-THE-KEYBOARD, when the sequence that leaves the context
also refocuses the window, so orrery forgets what it last told river. Only river
shows where its keyboard then is: on the hidden window, unless told to clear it."
  (check-empty-context-takes-the-keyboard 'refocus-and-next-context))

;;; The timing of a switch, and its controls.

(defparameter *timing-counts* '(5 5 5 5)
  "The windows in each context of the timing session: about 20 in 4.")

(defparameter *timing-rounds* 10
  "Passes over the contexts of the real timing test: three timed hops each.")

(defparameter *timing-bound-ms* 50
  "REQ-023's bound on a switch, at the 95th percentile, in milliseconds.")

(defun time-switches (next-command rounds)
  "Run ROUNDS passes over the contexts of a session with chrome on,
*TIMING-COUNTS* windows and one more pinned over them (SL-029 PHASE-09/EX-4),
F5 bound to NEXT-COMMAND: (samples failure windows contexts), as
MEASURE-SWITCHES gives the first two."
  (call-with-bound-session
   (list "F5" next-command "F6" 'to-first-context) (chrome-test-style)
   (lambda (display)
     (let ((contexts (populate-contexts *timing-counts*)))
       (in-wm (switch-context 1))
       (let* ((pin (nth-value 1 (spawn-recording-window)))
              ;; the pin is drawn in every context, so each render shows it
              (proxies (mapcar (lambda (windows) (window-proxies (cons pin windows)))
                               contexts)))
         (in-wm (pin-centred pin))
         (await-plan-sizes)
         (observing-windows
           (multiple-value-bind (samples failure)
               (measure-switches display
                                 (loop repeat rounds
                                       append (hops "F5" (seat-binding "F5")
                                                    "F6" (seat-binding "F6") proxies)))
             (list samples failure (1+ (reduce #'+ *timing-counts*))
                   (length proxies)))))))
   :session #'call-with-saving-session))

(defun timing-line (samples windows contexts)
  "One line stating SAMPLES' p95 and extent, and what the measurement is and is not."
  (format nil "p95=~,1F ms (min ~,1F, max ~,1F) over N=~D samples, ~D windows, ~
               ~D populated contexts plus the trailing blank: orrery's share only, ~
               a lower bound on REQ-023's key-to-visible interval; it does not ~
               verify REQ-023 (DEC-107)"
          (percentile 0.95 samples) (reduce #'min samples) (reduce #'max samples)
          (length samples) windows contexts))

(test switch-timing-is-under-the-bound
  (destructuring-bind (samples failure windows contexts)
      (time-switches 'next-context *timing-rounds*)
    (let ((problems (timing-problems samples failure *timing-bound-ms*)))
      (when samples
        (format t "~&switch timing: ~A~%" (timing-line samples windows contexts)))
      (is (null problems) "~{~A~^; ~}" problems))))

(test timing-rejects-a-slow-switch
  "A command that sleeps 60 ms before switching reports a time over the bound:
the harness sees the delay, which lies inside the interval from pressed."
  (destructuring-bind (samples failure windows contexts)
      (time-switches 'slow-next-context 2)
    (let ((problems (timing-problems samples failure *timing-bound-ms*)))
      (is (null failure) "~A" failure)
      (is (plusp (length samples)))
      (when samples
        (format t "~&slow control: ~A~%" (timing-line samples windows contexts))
        (is (>= (reduce #'min samples) 60) "the fastest sample, ~,1F ms, missed the delay"
            (reduce #'min samples)))
      (is (some (lambda (problem) (search "over the" problem)) problems)
          "the measurement was not rejected for its p95: ~S" problems))))

(test timing-rejects-a-no-op-switch
  "A command that does nothing yields no matching render, so no sample at all,
and the measurement fails."
  (destructuring-bind (samples failure windows contexts)
      (time-switches 'no-op-command 1)
    (declare (ignore windows contexts))
    (format t "~&no-op control: failure ~S, ~D samples~%" failure (length samples))
    (is (null samples) "the no-op switch gave samples ~S" samples)
    (is (search "no render matched" (or failure ""))
        "the failure was not an unmatched render: ~S" failure)
    (is (plusp (length (timing-problems samples failure *timing-bound-ms*)))
        "the measurement did not fail")))

;;; The matcher and the verdict, on hand-built brackets: no compositor.

(defun bracket (&key show hide)
  "A render bracket that sends show to the proxies SHOW and hide to HIDE."
  (append (loop for proxy in show collect (list 'rwm:river-window-v1-show proxy))
          (loop for proxy in hide collect (list 'rwm:river-window-v1-hide proxy))))

(test a-switch-render-shows-the-incoming-and-hides-the-outgoing
  (is-true (switch-render-p (bracket :show '(:b1 :b2) :hide '(:a1 :a2)) '(:b1 :b2) '(:a1 :a2)))
  (is-true (switch-render-p (bracket :show '(:s :b) :hide '(:a)) '(:s :b) '(:s :a))
           "a window in both contexts stays shown")
  (is-false (switch-render-p (bracket :show '(:a1 :a2) :hide '(:b1 :b2)) '(:b1 :b2) '(:a1 :a2))
            "the render after a no-op shows the outgoing windows")
  (is-false (switch-render-p (bracket :show '(:b1 :b2 :a1) :hide '(:a2)) '(:b1 :b2) '(:a1 :a2))
            "an outgoing window is still shown")
  (is-false (switch-render-p (bracket :show '(:b1 :b2) :hide '(:a1)) '(:b1 :b2) '(:a1 :a2))
            "an outgoing window is not hidden")
  (is-false (switch-render-p (bracket :show '(:b1) :hide '(:a1 :a2)) '(:b1 :b2) '(:a1 :a2))
            "an incoming window is not shown"))

(test timing-verdict-fails-a-failed-empty-or-slow-measurement
  (is (null (timing-problems (loop repeat 30 collect 10.0) nil 50)))
  (is (= 19 (percentile 0.95 (loop for i from 1 to 20 collect i))))
  (is (= 29 (percentile 0.95 (loop for i from 1 to 30 collect i))))
  (is (null (timing-problems (append (loop repeat 29 collect 10.0) '(900.0)) nil 50))
      "one outlier in thirty is the 95th percentile's allowance")
  (is (plusp (length (timing-problems '(10.0) "no render matched" 50))))
  (is (plusp (length (timing-problems '() nil 50))))
  (is (plusp (length (timing-problems (loop repeat 30 collect 60.0) nil 50)))))

;;; toggle-floating on a real compositor (SL-016 PHASE-05, REQ-016 criteria 1
;;; and 4). The tests call the command on the WM thread, bind no key and install
;;; their own tree; the style is theirs, so no default is read. The padding
;;; change is a live set-style: the suite cannot resize an output.

(defun window-standing (window)
  "What the WM thread has of WINDOW now: a list (:SHOWN placed-visibly :FOCUSED
primary-seat-focus :FLOATING in-the-floating-list :CONTEXT the-current-context),
each a boolean but the context."
  (in-wm (let* ((cell (presented-cell))
                (placement (plan-placement (cell-plan cell) window)))
           (list :shown (and placement (placement-visible-p placement) t)
                 :focused (eq window (seat-focus (current-seat) cell))
                 :floating (and (find window (floating-form cell) :key #'car) t)
                 :context (current-context)))))

(test toggling-a-window-floating-and-back-keeps-it-shown-and-focused-in-its-context
  (with-session (nil (bare-float-style))
    (with-observer
      (let ((a (tile-two-windows))
            (context (in-wm (current-context))))
        (is (equal (list :shown t :focused t :floating nil :context context)
                   (window-standing a))
            "fixture")
        (in-wm-settled (toggle-floating))
        (await-plan-sizes)
        (is (equal (list :shown t :focused t :floating t :context context)
                   (window-standing a))
            "floated")
        (in-wm-settled (toggle-floating))
        (await-plan-sizes)
        (is (equal (list :shown t :focused t :floating nil :context context)
                   (window-standing a))
            "tiled again")))))

(test a-new-window-that-floats-opens-at-the-size-its-client-chose
  ;; Only river shows that a waiting window is asked for its size, that the answer
  ;; comes, and that orrery then gets the manage sequence that places it (IMP-261).
  (with-saved-values (*new-window-floats-p*)
    (setf *new-window-floats-p*
          (lambda (window) (window-of-app-p window "chooser")))
    (with-session (nil (bare-float-style))
      (wait-for-seat)
      (spawn "foot --app-id=chooser --window-size-pixels=500x300")
      (flet ((chooser ()
               (in-wm (find-if (lambda (window) (window-of-app-p window "chooser"))
                               (wm-windows *wm*)))))
        (is-eventually (let ((window (chooser)))
                         (and window (getf (window-standing window) :floating)))
                       "it was never placed")
        (await-plan-sizes)
        (is (equal '(500 300) (cddr (shown-rect (chooser)))))
        (is (equal '(500 300) (multiple-value-list (window-size (chooser)))))
        (is-true (getf (window-standing (chooser)) :focused))))))

(test a-floats-box-survives-a-set-style-of-the-padding-and-a-second-toggle
  (with-session (nil (bare-float-style))
    (with-observer
      (let ((a (tile-two-windows)))
        (in-wm-settled (toggle-floating))
        (await-plan-sizes)
        (let ((box (in-wm (floating-box (presented-cell) a)))
              (before (shown-rect a))
              (count (observed-manage-count)))
          (set-style :padding '(20 30 40 50))
          (is-true (await-idle-after count) "the WM never went idle")
          (await-plan-sizes)
          (is (equalp box (in-wm (floating-box (presented-cell) a))) "the box was changed")
          (is (equal (in-wm (rect-form (floating-tile box (monitor-area (focused-monitor)) *style*)))
                     (shown-rect a))
              "the float is not the box placed in the new padded area")
          (is (not (equal before (shown-rect a))) "fixture: the padding moved nothing")
          (in-wm-settled (toggle-floating))
          (in-wm-settled (toggle-floating))
          (is (equalp box (in-wm (floating-box (presented-cell) a)))
              "floating it again made a new box"))))))

(test a-float-hanging-over-the-left-edge-is-shown-with-its-margin-inside
  (with-session (nil (bare-float-style))
    (with-observer
      (with-request-observer (rwm:river-window-v1 rwm:river-node-v1)
        (let* ((a (tile-two-windows))
               (proxy (in-wm (window-proxy a)))
               (node (in-wm (orrery.wm::window-node a)))
               (start (length (observed-requests))))
          (in-wm-settled (float-item (presented-cell) a (rect -1/4 1/4 1/2 1/2)))
          (await-plan-sizes)
          (destructuring-bind (x y width height) (shown-rect a)
            (declare (ignore height))
            (is (minusp x) "fixture: the float does not hang over the left edge")
            (is (>= (+ x width) 32) "less than the margin is inside the area")
            (let ((requests (nthcdr start (observed-requests))))
              (is-true (find-if (lambda (entry)
                                  (and (eq 'rwm:river-window-v1-show (first entry))
                                       (eq proxy (second entry))))
                                requests)
                       "the window was not shown")
              (is-true (member (list 'rwm:river-node-v1-set-position node x y) requests
                               :test #'equal)
                       "the window was not placed at (~D ~D)" x y))))))))

;;; Moving an outlined container (SL-018 PHASE-04): the keys are the test's own.

(test an-outlined-container-moves-to-the-next-context-and-keeps-its-arrangement
  "Three windows, two of them in a nested container; with that container
outlined, the move key takes both windows to the next context and leaves the
third filling the output; there they are shown, the one above the other."
  (call-with-bound-session
   '("F5" select-parent "F6" move-to-next-context "F7" next-context) (make-style)
   (lambda (display)
     (destructuring-bind (windows) (populate-contexts '(3))
       (destructuring-bind (a b c) windows
         (in-wm (install-tree '(share-h () a (share-v () b c))
                              (list (cons 'a a) (cons 'b b) (cons 'c c))))
         (await-plan-sizes)
         (with-observer
           (in-wm-settled (setf (seat-focus (current-seat) (presented-cell)) b)))
         (press display "F5")
         (press display "F6")
         (is-eventually (and (null (shown-rect b)) (null (shown-rect c)))
                        "the container's windows were not hidden")
         (await-plan-sizes)
         (destructuring-bind (width height)
             (rest (first (literal-sizes '(share-h () a) (list (cons 'a a))
                                         (in-wm (monitor-area (focused-monitor))))))
           (is (equal (list width height) (cddr (shown-rect a)))
               "the window left does not fill the output: ~S" (shown-rect a)))
         (press display "F7")
         (is-eventually (and (shown-rect b) (shown-rect c) (null (shown-rect a)))
                        "the container's windows were not shown in the next context")
         (await-plan-sizes)
         (destructuring-bind (bx by bw bh) (shown-rect b)
           (destructuring-bind (cx cy cw ch) (shown-rect c)
             (is (and (= bx cx) (= bw cw) (= bh ch) (= cy (+ by bh)))
                 "b and c are not stacked: ~S ~S" (shown-rect b) (shown-rect c)))))))))

;;; A pin on a real compositor (SL-029 PHASE-09, EX-3): the one run that proves
;;; river accepts what two cells' tiers send. Neither check asks orrery, whose
;;; account is what is under test: typed text is the client's record of the
;;; keyboard, and the window a click lands on is river's own hit test over what
;;; it draws. The click point is the centre of the box the test gave the
;;; window, over a tile of the other context that fills the output.

(defun output-centre ()
  "The centre (X . Y) of the layout the virtual pointer moves over."
  (cons (floor (car *pointer-extent*) 2) (floor (cdr *pointer-extent*) 2)))

(defun press-and-settle (display key-string)
  "Press KEY-STRING and wait until the manage sequences it set off are over and
river has drawn their result: a wait on river's own events, not a check."
  (let ((count (observed-manage-count)))
    (press display key-string)
    (await-idle-after count)))

(defun click-lands-on (window)
  "Click the centre of the output and wait until river reports an interaction
with WINDOW, the client its hit test found there."
  (let ((centre (output-centre)))
    (click-at (car centre) (cdr centre)))
  (await-interaction-with window))

(test a-focused-window-in-the-pinned-context-stays-on-screen-and-takes-typed-text-across-a-switch
  "A window floated in context 1 is not on screen in context 2: a click there
lands on context 2's tile (the control). Pinned and focused, it is: after the
switch the same click lands on it, and text typed reaches it and not the tile."
  (call-with-bound-session
   '("F5" next-context "F6" previous-context) (make-style)
   (lambda (display)
     (with-observer
       (with-virtual-pointer (display)
         (multiple-value-bind (pin-file pin) (spawn-recording-window)
           (in-wm (switch-context 2))
           (multiple-value-bind (tile-file tile) (spawn-recording-window)
             (in-wm (switch-context 1))
             (await-plan-sizes)
             (in-wm-settled (float-centred pin))
             (press-and-settle display "F5")
             (click-lands-on tile)
             (press-and-settle display "F6")
             (in-wm-settled (pin-window pin)
                            (focus-window pin))
             (press-and-settle display "F5")
             (type-line display "p")
             (await-text pin-file "p")
             (is (null (search "p" (typed-text tile-file)))
                 "the tile got the text typed to the pin: ~S" (typed-text tile-file))
             (click-lands-on pin))))))))
