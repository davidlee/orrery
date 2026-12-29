(in-package #:orrery/tests)

(def-suite* bindings :in :integration)

;;; Keys are typed with wtype; what happened to them is read back from the
;;; windows themselves, so these tests see keyboard focus as a client does.

(test unbound-text-reaches-newest-window
  (with-session (display)
    (flet ((sized-p ()
             (in-wm (and (= 2 (length (wm-windows *wm*)))
                         (every (lambda (window)
                                  (and (plusp (window-width window))
                                       (plusp (window-height window))))
                                (wm-windows *wm*))))))
      (let ((older (spawn-recording-window))
            (newest (spawn-recording-window)))
        (is-eventually (sized-p)
                       "the two windows never took a size: ~S"
                 (in-wm (mapcar (lambda (window)
                                  (list (window-width window) (window-height window)))
                                (wm-windows *wm*))))
        (type-line display "x")
        (is-eventually (search "x" (typed-text newest))
                       "the newest window got no text. Older: ~S Newest: ~S"
                       (typed-text older) (typed-text newest))
        (is (string= "" (typed-text older))
            "the older window got the text. Older: ~S Newest: ~S"
            (typed-text older) (typed-text newest))))))

(test call-in-wm-resignals-error
  ;; WITH-SKIPPED-WM-ERRORS for its fresh error log: the count is this test's.
  (with-skipped-wm-errors
    (with-session ()
      (let ((condition (handler-case
                           (progn (call-in-wm (lambda () (error "boom"))) nil)
                         (error (condition) condition))))
        (is-true condition "call-in-wm did not signal the error in the caller")
        (is (search "boom" (princ-to-string condition))
            "the condition ~S does not mention boom" condition)
        (is (eq :alive (in-wm :alive))
            "the WM did not answer call-in-wm after the error")
        (is (= 1 (length (contained-errors)))
            "the failed call was not logged once: ~S" (contained-errors))))))

(test call-in-wm-resignals-stack-exhaustion
  ;; Not an ERROR: before IMP-005's live check it escaped CALL-IN-WM's handler,
  ;; the WM thread skipped it, and the caller waited forever.
  (with-skipped-wm-errors
    (with-session ()
      (is (typep (handler-case (progn (call-in-wm (lambda () (recurse-forever 0))) nil)
                   (storage-condition (condition) condition))
                 'storage-condition)
          "call-in-wm did not signal the stack exhaustion in the caller")
      (is (eq :alive (in-wm :alive))
          "the WM did not answer call-in-wm after the stack exhaustion")
      (is (null (skipped-errors)) "the WM thread skipped ~S" (skipped-errors))
      (is (= 1 (length (contained-errors)))
          "the failed call was not logged once: ~S" (contained-errors)))))

(test recording-command-records-seat
  (with-session ()
    (let ((proxy (wait-for (lambda () (primary-seat-value #'seat-proxy)))))
      (is-true proxy "river announced no seat")
      (with-recordings
        (in-wm (let ((*seat* (current-seat))) (record-seat)))
        (is (equal (list proxy) (recorded-seats)))))))

;;; Binding objects: reconciliation makes river's view of a seat match its
;;; keymap, and the REPL API (bind, unbind) drives it.

(test bind-creates-binding-object
  (with-saved-root-keymap
    ;; no default bindings, so after the unbind the seat should hold none
    (setf *root-keymap* (empty-keymap))
    (with-session ()
      (wait-for-seat)
      (bind-and-wait "Super+x" 'record-seat)
      (let ((remembered (seat-binding "Super+x")))
        (bind "Super+x" 'record-context)
        (is (eq remembered (seat-binding "Super+x"))
            "rebinding replaced the binding object: ~S then ~S"
            remembered (seat-binding "Super+x")))
      (unbind "Super+x")
      (is-eventually (null (seat-binding "Super+x"))
                     "the seat still holds a binding object after unbind: ~S"
                     (seat-binding "Super+x"))
      (is (eql 0 (seat-binding-count))
          "expected no binding objects, got ~S" (seat-binding-count)))))

(test invalid-key-raises-in-caller
  (with-saved-root-keymap
    (with-session ()
      (let ((before (in-wm (symbol-value '*root-keymap*))))
        (signals invalid-key (bind "Super+Retrun" 'record-seat))
        (is (eq before (in-wm (symbol-value '*root-keymap*)))
            "an invalid key changed the root keymap")
        (is (eq :alive (in-wm :alive))
            "the WM did not answer after the invalid key")))))

(test keymap-survives-restart
  (with-saved-root-keymap
    (with-headless-river (display)
      (with-orrery (display)
        (wait-for-seat)
        (bind-and-wait "Super+x" 'record-seat))
      (is (null *wm*) "fixture: orrery is still running after stop")
      (bind "Super+y" 'record-seat)
      (with-orrery (display)
        (is-eventually (in-wm (current-seat))
                       "the second WM never got a seat: river did not announce one ~
                        after a reconnect (the EX-5 assumption)")
        (is-eventually (and (binding-object-p (seat-binding "Super+x"))
                            (binding-object-p (seat-binding "Super+y")))
                       "after restart the seat holds ~S for Super+x and ~S for Super+y"
                       (seat-binding "Super+x") (seat-binding "Super+y"))))))

(test bind-runs-on-the-wm-thread
  "ADR-002: with orrery running, a keymap update from another thread runs on
the WM thread, and a bind made on the WM thread itself (as a command would)
takes effect without waiting on the mailbox."
  (with-saved-root-keymap
    (with-session ()
      (wait-for-seat)
      (let ((seen nil))
        (update-keymap '*root-keymap*
                       (lambda (keymap)
                         (setf seen sb-thread:*current-thread*)
                         keymap))
        (is (eq (wm-thread *wm*) seen)
            "the update ran on ~S, not the WM thread" seen))
      (in-wm (bind "Super+z" 'record-seat))
      (is-eventually (binding-object-p (seat-binding "Super+z"))
                     "no binding object after a bind on the WM thread"))))

(test update-keymap-refuses-non-keymap-while-running
  (with-saved-root-keymap
    (with-session ()
      (let ((before (symbol-value '*root-keymap*)))
        (signals type-error (update-keymap '*root-keymap* (constantly 42)))
        (is (eq before (in-wm (symbol-value '*root-keymap*)))
            "a non-keymap replaced the root keymap")
        (is (eq :alive (in-wm :alive))
            "the WM did not answer after the refused update")))))

;;; Presses: a bound key runs its command on the WM thread with *seat* bound.
;;; "Records nothing" is only asserted after a later positive event (a sentinel
;;; press that records, or text that reaches a window's file), never a sleep.

(test bound-key-runs-command
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window))
            (proxy (current-seat-proxy)))
        (bind-and-wait "x" 'record-seat)
        (bind-and-wait "t" 'record-context)
        (with-recordings
          ;; focus: unbound text reaches the window
          (type-line display "y")
          (await-text file "y")
          ;; x is bound with no modifier, so its text would reach the file if
          ;; it were not grabbed
          (press display "x")
          (is-true (await-recorded 1) "x recorded ~S, not once" (recorded-seats))
          (press display "t")
          (is-true (await-marks 1) "t noted ~S, not once" (marks))
          ;; a later positive event: unbound text reaches the file
          (type-line display "z")
          (await-text file "z")
          (is (not (search "x" (typed-text file)))
              "the bound key reached the window: ~S" (typed-text file))
          (is (equal (list proxy) (recorded-seats))
              "recorded ~S, expected exactly one press of x for ~S"
              (recorded-seats) proxy)
          (destructuring-bind (&optional tag thread seat-proxy) (first (marks))
            (is (eq :context tag) "no context noted: ~S" (marks))
            (is (eq (wm-thread *wm*) thread)
                "the command ran on ~S, not the WM thread" thread)
            (is (eq proxy seat-proxy)
                "*seat* held proxy ~S, expected ~S" seat-proxy proxy)))))))

(test modifiers-must-match
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        (bind-and-wait "Super+x" 'record-seat)
        (with-recordings
          ;; plain x is not Super+x: it reaches the window, and records nothing
          (type-line display "x")
          (await-text file "x")
          (press display "Super+x")
          (is-true (await-recorded 1)
                   "Super+x recorded ~S, not once" (recorded-seats))
          ;; the earlier plain x ran before this positive event
          (is (equal (list (current-seat-proxy)) (recorded-seats))
              "recorded ~S after x and Super+x" (recorded-seats)))))))

(test rebind-takes-effect-at-once
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+x" 'record-seat)
      (with-recordings
        (let ((before (seat-binding "Super+x")))
          (press display "Super+x")
          (is-true (await-recorded 1) "the first press recorded ~S" (recorded-seats))
          (bind "Super+x" 'record-other)
          (is (eq before (seat-binding "Super+x"))
              "rebinding replaced the binding object: ~S then ~S"
              before (seat-binding "Super+x"))
          (press display "Super+x")
          (is-true (await-marks 1) "the new command noted ~S, not once" (marks))
          (is (equal '(:other) (marks)) "the new command noted ~S" (marks))
          (is (= 1 (length (recorded-seats)))
              "the old command ran again: ~S" (recorded-seats)))))))

(test unbind-stops-key
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        ;; x is bound with no modifier, so once unbound its text reaches the
        ;; window: that text is the positive event proving the press arrived
        (bind-and-wait "x" 'record-seat)
        (with-recordings
          (press display "x")
          (is-true (await-recorded 1) "the bound key recorded ~S" (recorded-seats))
          (unbind "x")
          (is-eventually (null (seat-binding "x"))
                         "the seat still holds ~S after unbind" (seat-binding "x"))
          (type-line display "x")
          (await-text file "x")
          (is (= 1 (length (recorded-seats)))
              "the unbound key still recorded: ~S" (recorded-seats)))))))

(test failing-command-is-contained
  ;; WITH-SKIPPED-WM-ERRORS for its fresh error log: the count is this test's.
  (with-skipped-wm-errors
    (with-saved-root-keymap
      (with-session (display)
        (wait-for-seat)
        (bind-and-wait "Super+e" 'failing-command)
        (bind-and-wait "Super+x" 'record-seat)
        (with-recordings
          (press display "Super+e")
          (press display "Super+x")
          (is-true (await-recorded 1)
                   "the press after the failing command recorded ~S" (recorded-seats))
          (is (eq :alive (in-wm :alive))
              "the WM did not answer after the failing command")
          (is (= 1 (length (contained-errors)))
              "the failing command was not logged once: ~S" (contained-errors)))))))

(test shift-binding-fires
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+Shift+q" 'record-seat)
      (with-recordings
        (press display "Super+Shift+q")
        (is-true (await-recorded 1)
                 "Super+Shift+q recorded ~S, not once" (recorded-seats))
        (is (equal (list (current-seat-proxy)) (recorded-seats))
            "recorded ~S" (recorded-seats))))))

;;; The commands the defaults bind, on keys these tests set themselves: no test
;;; reads the shipped root keymap. Super+Tab runs focus-last by name, which no
;;; shipped key reaches.

(test default-keys
  "The commands the defaults bind, on the test's own keys: Super+Return spawns
a window (foot, counted: the window count is the one thing orrery can see of
it); Super+Tab focuses the previous window; Super+Shift+q closes the focused
one and focus falls back.

Windows, oldest first: A and B record typed text; Super+Return adds the shell
window C, which takes focus. History C B A. Super+Tab goes to B, a second
Super+Tab to C. Super+Shift+q closes C, and history falls back to B."
  (with-saved-values (*root-keymap* orrery.commands::*terminal*)
    (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal
          *root-keymap* (test-keymap "Super+Return" 'spawn-terminal
                                     "Super+Tab" 'focus-last
                                     "Super+Shift+q" 'close-window))
    (with-session (display)
      (wait-for-seat)
      (let ((file-a (spawn-recording-window))
            (file-b (spawn-recording-window))
            (shell-window nil))
        (is (= 2 (window-count)) "fixture: ~D windows, expected 2" (window-count))
        ;; Super+Return adds the shell window C, which takes focus
        (press-and-await-focus-change display "Super+Return")
        (is-eventually (= 3 (window-count))
                       "Super+Return left ~D windows, expected 3" (window-count))
        (setf shell-window (in-wm (seat-focus (current-seat) (presented-cell))))
        ;; Super+Tab: the previous window is B
        (press-and-await-focus-change display "Super+Tab")
        (type-line display "p")
        (await-text file-b "p")
        (is (string= "" (typed-text file-a))
            "Super+Tab sent text to the older window: ~S" (typed-text file-a))
        ;; Super+Tab again: back to the shell window C
        (press-and-await-focus-change display "Super+Tab")
        (is (eq shell-window (in-wm (seat-focus (current-seat) (presented-cell))))
            "the second Super+Tab did not return to the shell window")
        ;; Super+Shift+q closes C; focus falls back to B
        (press display "Super+Shift+q")
        (is-eventually (not (member shell-window (in-wm (wm-windows *wm*))))
                       "the shell window is still in the WM after Super+Shift+q")
        (is-eventually (= 2 (window-count))
                       "Super+Shift+q left ~D windows, expected 2" (window-count))
        (type-line display "f")
        (await-text file-b "f")
        (is (string= "" (typed-text file-a))
            "the fallback was the oldest window, not the most recent: ~S"
            (typed-text file-a))))))

(test super-right-focuses-the-window-on-the-right-in-column-in-row
  "In column-in-row, a ((b c)) d, Super+Right from b focuses d, the window on
b's right in the plan; tree order would give c. Typed text shows the client
side; the WM is watched only passively after the press. The key is the test's
own, bound inside WITH-SAVED-ROOT-KEYMAP: the shipped keymap is not read."
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+Right" 'focus-right)
      (with-observer
        (let* ((names '(a b c d))
               (recordings (loop repeat (length names)
                                 collect (multiple-value-list
                                          (spawn-recording-window))))
               (files (mapcar #'cons names (mapcar #'first recordings)))
               (leaves (mapcar #'cons names (mapcar #'second recordings))))
          (flet ((text (name) (typed-text (leaf name files))))
            (in-wm-settled
              (install-tree (named-form :column-in-row) leaves)
              (setf (seat-focus (current-seat) (presented-cell))
                    (leaf 'b leaves)))
            ;; Type only once the press's manage sequence has sent the focus.
            (let ((count (observed-manage-count)))
              (press display "Super+Right")
              (is-true (await-idle-after count)
                       "no manage sequence followed the press"))
            (type-line display "m")
            (await-text (leaf 'd files) "m")
            (is (string= "" (text 'c))
                "the text reached c, next in tree order: ~S" (text 'c))
            (is (string= "" (text 'b))
                "the text stayed with b: ~S" (text 'b))))))))

;;; set-style through the WM thread (ADR-002). These change the global *STYLE*.

(test set-style-from-two-threads-posted-before-the-wm-thread-runs-both-apply
  (with-session (nil (test-style :inner-gap 1))
    (spawn-windows 1)
    (let ((hold (sb-thread:make-semaphore))
          (entered (sb-thread:make-semaphore))
          (gap 7)
          (padding '(1 2 3 4)))
      (let ((holder (sb-thread:make-thread
                     (lambda ()
                       (call-in-wm (lambda ()
                                     (sb-thread:signal-semaphore entered)
                                     (sb-thread:wait-on-semaphore hold))))
                     :name "orrery test holder")))
        (is-true (sb-thread:wait-on-semaphore entered :timeout 10)
                 "the WM thread never ran the holding thunk")
        (let ((setters (list (sb-thread:make-thread
                              (lambda ()
                                (handler-case (set-style :inner-gap gap)
                                  (error (condition) condition)))
                              :name "orrery test set-style gap")
                             (sb-thread:make-thread
                              (lambda ()
                                (handler-case (set-style :padding padding)
                                  (error (condition) condition)))
                              :name "orrery test set-style padding"))))
          (sleep 0.5)
          ;; Both calls wait on the held WM thread: they apply the change
          ;; there, not in their own threads.
          (is (every #'sb-thread:thread-alive-p setters)
              "a set-style call returned while the WM thread was held")
          (sb-thread:signal-semaphore hold)
          (sb-thread:join-thread holder)
          (dolist (outcome (mapcar #'sb-thread:join-thread setters))
            (is (typep outcome 'style) "set-style answered ~S" outcome))))
      (let ((style (in-wm *style*)))
        (is (= gap (style-inner-gap style)))
        (is (equal padding (style-padding style))))
      (let ((plan-style (plan-style (current-plan))))
        (is (and plan-style
                 (= gap (style-inner-gap plan-style))
                 (equal padding (style-padding plan-style)))
            "the plan was evaluated with ~S" plan-style)))))

(test set-style-shows-in-the-plan-at-once
  (with-session (nil (test-style :inner-gap 1))
    (spawn-windows 2)
    (set-style :inner-gap 11)
    (let ((plan-style (plan-style (current-plan))))
      (is (and plan-style (= 11 (style-inner-gap plan-style)))
          "the next plan carries ~S" plan-style))))

(test set-style-title-bars-titles-the-tiled-windows-at-once
  ;; EX-1: on through set-style, resolved from the plan's style. The style, its
  ;; :title-bars and the rule the windows arrive in are the test's own, never
  ;; the shipped defaults (STD-001)
  (with-saved-values (*default-rule*)
    (setf *default-rule* 'share-h)
    (with-session (nil (test-style :bar-height 10 :title-bars nil))
      (spawn-windows 2)
      (is (null (plan-bars (current-plan))) "a bar before the option is on")
      (set-style :title-bars t)
      (let ((bars (plan-bars (current-plan))))
        (is (= 2 (length bars)) "one title per tiled window: ~S" bars)
        (is (every (lambda (bar) (eq :title (bar-kind bar))) bars))))))

;;; Button bindings (SL-012): a button is bound like a key, and river gets a
;;; pointer binding object for it. Each test holds a keyboard (its probes are
;;; root bindings) and binds what it presses.

(test button-binding-lifecycle
  (with-saved-root-keymap
    (setf *root-keymap* (empty-keymap))
    (with-session (display)
      (wait-for-seat)
      (with-held-modifiers (display "Super")
        (let ((before (seat-binding-count)))
          (bind-and-wait "Super+MouseLeft" 'record-seat)
          (let ((remembered (seat-binding "Super+MouseLeft")))
            (is (typep remembered 'rwm:river-pointer-binding-v1)
                "a button's binding object is ~S" remembered)
            (is (= (1+ before) (seat-binding-count)))
            (bind "Super+MouseLeft" 'record-context)
            (is (eq remembered (seat-binding "Super+MouseLeft"))
                "rebinding replaced the binding object: ~S then ~S"
                remembered (seat-binding "Super+MouseLeft"))
            (is (= (1+ before) (seat-binding-count))))
          (unbind "Super+MouseLeft")
          (is-eventually (null (seat-binding "Super+MouseLeft"))
                         "the seat still holds a binding object after unbind: ~S"
                         (seat-binding "Super+MouseLeft"))
          (is (= before (seat-binding-count))
              "expected ~D binding objects, got ~S" before (seat-binding-count)))))))

(defun unfocused-window ()
  "A window of the current cell's tree the primary seat does not have in focus."
  (find (primary-seat-focus) (tree-windows (current-tree)) :test-not #'eq))

(test clicking-an-unfocused-window-focuses-it
  ;; the test supplies its rule: a new root takes *default-rule*, and
  ;; side by side each window has a tile of its own to click
  (with-saved-values (*default-rule*)
    (setf *default-rule* 'share-h)
    (with-session (display)
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display)
          (with-virtual-pointer (display)
            (let ((target (unfocused-window)))
              (click-window target)
              (await-interaction-with target)
              (is-eventually (eq target (primary-seat-focus))
                             "the click did not focus the window; focus is ~S"
                             (primary-seat-focus)))))))))

(test mode-local-button
  "A mode binds MouseMiddle: inside the mode a press runs it, and leaving the
mode destroys the pointer binding object, so a later press runs nothing and
river reports it to the window under the pointer: with no modifiers held a click
focuses that window, which it could not if the binding still ate the press. The
hold's probes are root bindings, so the mode is entered and left inside it."
  (with-saved-values (*root-keymap* *test-sticky-keymap* *cancel-keys* *default-rule*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap)
          *test-sticky-keymap* (keymap-bind (empty-keymap :exit :sticky)
                                            (parse-key "MouseMiddle") 'record-other)
          *cancel-keys* (test-cancel-keys))
    (with-session (display)
      (wait-for-seat)
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display)
          (with-virtual-pointer (display)
            (with-recordings
              (is (null (seat-binding "MouseMiddle")) "fixture: bound at root")
              (in-wm (enter-mode (current-seat) '*test-sticky-keymap*))
              (await-mode '*test-sticky-keymap*)
              (await-binding "MouseMiddle")
              (pointer-press "MouseMiddle")
              (pointer-release "MouseMiddle")
              (is-true (await-marks 1) "the mode's button never ran; marks ~S" (marks))
              (in-wm (leave-mode (current-seat)))
              (await-root)
              (is-eventually (null (seat-binding "MouseMiddle"))
                             "the seat still holds ~S after leaving the mode"
                             (seat-binding "MouseMiddle"))
              (let ((target (unfocused-window)))
                (click-window target "MouseMiddle")
                (await-interaction-with target)
                (is-eventually (eq target (primary-seat-focus))
                               "the press after the mode was eaten: focus is ~S"
                               (primary-seat-focus)))
              (in-wm nil)
              (is (equal '(:other) (marks))
                  "a press after leaving the mode ran the binding: ~S" (marks)))))))))

;;; A wheel on the river under test (SL-057): orrery runs it, or says on stderr
;;; that it cannot. The keys bound beside it work either way.

(defmacro with-standard-error ((said) &body body)
  "Run BODY with what any thread writes to *ERROR-OUTPUT* kept, and SAID a local
function answering it. The global value is set: the WM thread reads that one."
  (let ((stream (gensym "STREAM"))
        (saved (gensym "SAVED")))
    `(let ((,stream (make-string-output-stream))
           (,saved (sb-ext:symbol-global-value '*error-output*)))
       (setf (sb-ext:symbol-global-value '*error-output*)
             (make-broadcast-stream ,saved ,stream))
       (unwind-protect
            (let (kept)
              (flet ((,said ()
                       (setf kept (concatenate 'string kept
                                               (get-output-stream-string ,stream)))))
                ,@body))
         (setf (sb-ext:symbol-global-value '*error-output*) ,saved)))))

(test a-wheel-binding-is-run-or-named-never-dropped
  (with-saved-values (*root-keymap*)
    (setf *root-keymap* (test-keymap "Super+WheelUp" 'record-mode
                                     "Super+x" 'record-other))
    (with-standard-error (said)
      (with-session (display)
        (wait-for-seat)
        (await-binding "Super+x")
        (with-recordings
          (if (global-offered-p display "river_axis_bindings_v1")
              (progn
                (await-binding "Super+WheelUp")
                (with-held-modifiers (display "Super")
                  (with-virtual-pointer (display)
                    (scroll-notches :vertical-scroll -1)
                    (is-true (await-marks 1) "the wheel step ran nothing")))
                (is (not (search "river_axis_bindings_v1" (said)))
                    "a wheel that works was named as left out: ~S" (said)))
              (is (search "Super+WheelUp." (said))
                  "the wheel was dropped without a word: ~S" (said)))
          (let ((before (length (marks))))
            (press display "Super+x")
            (is-true (await-marks (1+ before)) "the key ran nothing"))
          (is (eq :other (car (last (marks))))
              "not the key's command: ~S" (marks)))))))
