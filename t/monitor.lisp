;;;; Monitors, and a cell for each in every context (SL-058): which is focused, what
;;;; each shows and where it is drawn, and the questions that ask every cell of a
;;;; context. TWO-MONITOR-WM has DP-1, focused, and DP-2.

(in-package #:orrery/tests)

(def-suite* monitor :in :unit)

(defun is-cell-for-each-monitor (wm)
  "Check that every context of WM has exactly one cell for each of its monitors, each a
cell of its own."
  (dolist (context (all-contexts wm))
    (is (null (set-exclusive-or (cells-of context)
                                (mapcar (lambda (monitor) (context-cell context monitor))
                                        (wm-monitors wm))))))
  (is (= (* (length (all-contexts wm)) (length (wm-monitors wm)))
         (length (remove-duplicates (wm-cells wm))))))

(test a-new-wm-has-one-monitor-with-no-identity
  (let* ((wm (make-instance 'wm))
         (monitor (first (wm-monitors wm))))
    (is (= 1 (length (wm-monitors wm))))
    (is (eq monitor (focused-monitor wm)))
    (is (= 7 (length (monitor-id monitor))))
    (is (null (monitor-connector monitor)))
    (is (null (monitor-description monitor)))
    (is (null (monitor-output monitor)))
    (is-cell-for-each-monitor wm)))

(test every-context-has-a-cell-for-every-monitor-whichever-came-first
  (let* ((wm (make-pad-wm :contexts '((:name "web"))))
         (added (add-monitor wm)))
    (is (eq added (car (last (wm-monitors wm)))) "used last of all")
    (is-cell-for-each-monitor wm)
    (add-context wm)
    (ensure-pad "later" wm)
    (is-cell-for-each-monitor wm)))

(test a-cell-given-to-a-new-context-is-the-focused-monitors
  (let* ((wm (two-monitor-wm))
         (cell (make-cell :minter (wm-minter wm)))
         (context (add-context wm cell)))
    (is (eq cell (cell-of wm context "DP-1")))
    (is (not (eq cell (cell-of wm context "DP-2"))))))

(test a-context-has-no-cell-for-another-wms-monitor
  (signals error
    (context-cell (current-context (make-test-wm)) (focused-monitor (make-test-wm)))))

;;; Worked out, never stored

(test what-each-monitor-shows-is-its-held-context-or-the-shared-one
  (let* ((wm (two-monitor-wm :contexts '((:name "web"))))
         (shared (shared-context wm))
         (web (find-context wm "web"))
         (dp-1 (monitor-on wm "DP-1"))
         (dp-2 (monitor-on wm "DP-2")))
    (is (eq dp-1 (focused-monitor wm)))
    (is (eq shared (monitor-context dp-2 wm)) "it follows")
    (is (eq (cell-of wm shared "DP-2") (presented-cell wm dp-2)))
    (setf (monitor-held-context dp-2) web)
    (is (eq web (monitor-context dp-2 wm)))
    (is (eq (cell-of wm web "DP-2") (presented-cell wm dp-2)))
    (is (eq shared (current-context wm)) "the focused monitor holds none")
    (is (eq (cell-of wm shared "DP-1") (presented-cell wm)))
    (setf (wm-monitors wm) (list dp-2 dp-1))
    (is (eq dp-2 (focused-monitor wm)) "used last")
    (is (eq web (current-context wm)))
    (is (eq shared (shared-context wm)) "a hold does not change the shared one")
    (is (eq (cell-of wm web "DP-2") (presented-cell wm)))
    (setf (monitor-output dp-2) nil)
    (is (eq dp-1 (focused-monitor wm)) "one not connected gives way")
    (is (eq (cell-of wm shared "DP-1") (presented-cell wm)))))

(test a-monitors-area-is-what-panels-leave-of-its-own-output
  (let* ((wm (two-monitor-wm))
         (dp-2 (monitor-on wm "DP-2")))
    (is (equalp (rect 100 0 200 100) (monitor-area dp-2)))
    (setf (output-non-exclusive-area (monitor-output dp-2)) (rect 100 20 200 80))
    (is (equalp (rect 100 20 200 80) (monitor-area dp-2)))
    (setf (monitor-output dp-2) nil)
    (is (null (monitor-area dp-2)) "its output is not one river has sized for another")))

(test a-monitor-that-is-not-connected-has-no-rect-and-no-area
  ;; not the focused and only one either, though an output is sized
  (let ((wm (make-test-wm)))
    (add-bare-output wm)
    (is (null (monitor-rect (focused-monitor wm))))
    (is (null (monitor-area (focused-monitor wm))))
    (let ((other (add-monitor wm)))
      (is (null (monitor-rect other)))
      (is (null (monitor-area other))))))

(test what-a-monitor-shows-is-cut-to-its-output-once-another-output-is-connected
  (let* ((wm (two-monitor-wm))
         (dp-1 (monitor-on wm "DP-1"))
         (dp-2 (monitor-on wm "DP-2")))
    (setf (output-non-exclusive-area (monitor-output dp-1)) (rect 0 20 100 80))
    (is (equalp (rect 0 0 100 100) (cut-rect dp-1 wm)) "the output, not its free area")
    (is (equalp (rect 100 0 200 100) (cut-rect dp-2 wm)))
    (unplug wm "DP-2")
    (is (null (cut-rect dp-1 wm)) "one output: nothing is cut")
    (is (null (cut-rect dp-2 wm)) "a monitor that is not connected shows nothing")))

(test an-output-no-monitor-has-yet-makes-a-cut
  (let ((wm (make-test-wm :area '(0 0 1000 600))))
    (is (null (cut-rect (focused-monitor wm) wm)) "fixture: one output cuts already")
    (add-bare-output wm)
    (is (equalp (rect 0 0 1000 600) (cut-rect (focused-monitor wm) wm)))))

;;; The questions that ask every cell

(defun far-window-wm ()
  "A TWO-MONITOR-WM of an empty current context and one with no name, whose window A is
tiled on DP-2 and nowhere else: (values WM THAT-CONTEXT A)."
  (let* ((a (identified-window "a"))
         (wm (register-windows (two-monitor-wm) a))
         (context (add-context wm)))
    (tile-last (cell-of wm context "DP-2") a)
    (add-context wm)
    (tidy-contexts wm)
    (values wm context a)))

(test a-context-whose-only-window-is-on-the-second-monitor-is-not-blank-and-is-kept
  (multiple-value-bind (wm context a) (far-window-wm)
    (is (not (context-blank-p context)))
    (is (eq context (find-context wm context)) "the tidy kept it")
    (is (equal (list context) (window-contexts wm a)))
    (is (equal (list (cell-of wm context "DP-2")) (window-cells wm a)))
    (is (null (orphans wm)))
    (dolist (cell (cells-of context))
      (is (eq context (cell-context wm cell))))))

(test a-window-in-two-cells-of-a-context-is-one-window-of-it-in-two-cells
  (multiple-value-bind (wm context a) (far-window-wm)
    (add-floats (cell-of wm context "DP-1") (floats-in-box a))
    (is (equal (list a) (context-windows context)))
    (is (equal (list context) (window-contexts wm a)))
    (is (equal (cells-of context) (window-cells wm a)))))

(test an-embed-on-the-second-monitor-keeps-its-host-until-its-home-goes
  (let* ((wm (two-monitor-wm :contexts '((:name "web"))))
         (host (add-context wm))
         (web (find-context wm "web")))
    (add-context wm)
    (tile-last (cell-of wm host "DP-2") (embed-of wm web "DP-2"))
    (tidy-contexts wm)
    (is (eq host (find-context wm host)) "an embed is not nothing")
    (is (equal (list (context-id web))
               (mapcar #'embed-context-id (context-embeds host))))
    (setf (context-name web) "named still")
    (remove-context wm web)
    (is (null (find-context wm host)) "blank without the embed, so collected")))

(test removing-a-context-takes-its-windows-of-every-monitor
  (destructuring-bind (a b f) (adopted-windows :a :b :f)
    (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b f))
           (doomed (current-context wm))
           (seat (first (wm-seats wm)))
           (far (cell-of wm doomed "DP-2")))
      (tile-last far a b)
      (add-floats far (floats-in-box f))
      (focus-in-order seat far (list b f))
      (let ((warnings (warnings-from (lambda () (remove-context wm doomed)))))
        (is (= 1 (length warnings)))
        (is (search "3 windows" (first warnings)) "a counts once: ~S" warnings))
      (is (equal (list a b f) (orphans wm)))
      (is (equalp (apply #'rect *float-box*) (orrery.wm::window-remembered-box f)))
      (is (null (seat-stored-history seat)) "no seat remembers an occurrence there"))))

(test attach-window-adds-no-second-occurrence-of-a-window-the-context-has-elsewhere
  (multiple-value-bind (wm context a) (far-window-wm)
    (switch-to-context wm context)
    (run-command wm #'attach-window a)
    (is (equal (list (cell-of wm context "DP-2")) (window-cells wm a)))))

(test an-overlay-has-a-place-for-a-float-on-either-monitor-and-none-for-a-tile
  (let* ((f (identified-window "f"))
         (wm (register-windows (two-monitor-wm) f))
         (*wm* wm)
         (pad (ensure-pad "pad" wm))
         (cell (cell-of wm pad "DP-2")))
    (tile-last cell f)
    (is (null (orrery.commands::window-place f)))
    (float-item cell f (apply #'rect *float-box*))
    (is (eq cell (orrery.commands::window-place f)))))

(test the-queries-tell-of-the-windows-and-embeds-of-every-cell-once
  (multiple-value-bind (wm context a) (far-window-wm)
    (let ((b (identified-window "b"))
          (id (context-id context))
          (home (context-id (current-context wm))))
      (register-windows wm a b)
      (name-context wm context "far")
      (tile-last (cell-of wm context "DP-1") b (embed-of wm (current-context wm) "DP-1"))
      (tile-last (cell-of wm context "DP-2") (embed-of wm (current-context wm) "DP-1"))
      (edit-marks (cell-of wm context "DP-2") a
                  (lambda (marks) (with-mark marks :minimised :on)))
      (let ((item (first (served-items wm "contexts" :arguments '("far")))))
        (is (equal '("b" "a") (array-list (item-field item "windows"))))
        (is (equal (list home) (array-list (item-field item "embeds")))))
      (let ((windows (served-items wm "windows")))
        (is (equal (list id) (array-list (field-of windows "a" "contexts"))))
        (is (equal (list id) (array-list (field-of windows "a" "minimised"))))))))

(test the-queries-tell-of-a-window-zoomed-or-minimised-on-both-monitors-once
  (multiple-value-bind (wm context a) (far-window-wm)
    (add-floats (cell-of wm context "DP-1") (floats-in-box a))
    (register-windows wm a)
    (flet ((check (mark value &rest fields)
             (dolist (connector '("DP-1" "DP-2"))
               (edit-marks (cell-of wm context connector) a
                           (lambda (marks) (with-mark marks mark value))))
             (let ((windows (served-items wm "windows")))
               (dolist (field fields)
                 (is (equal (list (context-id context))
                            (array-list (field-of windows "a" field)))
                     "~A" field)))))
      (check :fullscreen :on "contexts" "fullscreen")
      (check :fullscreen :off)
      (check :maximized :on "maximised")
      (check :minimised :on "minimised"))))

(test a-windows-output-is-the-display-whose-stack-shows-it-in-the-query-and-in-the-feed
  "The top one of those that show it, as for what is drawn; null when none does."
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat))
    (destructuring-bind (both elsewhere orphan padded embedded)
        (adopted-windows :both :elsewhere :orphan :padded :embedded)
      (register-windows wm a b both elsewhere orphan padded embedded)
      (tile-last near both)
      (tile-last far both (embed-of wm "web" "DP-1"))
      (tile-last (cell-of wm "web" "DP-1") embedded)
      (tile-last (cell-of wm "web" "DP-2") elsewhere)
      (add-floats (cell-of wm (ensure-pad "pad" wm) "DP-2") (floats-in-box padded))
      (edit-marks far b (lambda (marks) (with-mark marks :minimised :on)))
      (dolist (window (wm-windows wm))
        (setf (window-identifier window) (string-downcase (window-proxy window))))
      (flet ((is-shown-on (&rest connectors)
               (let ((served (served-items wm "windows"))
                     (facts (snapshot-windows (state-snapshot wm))))
                 (loop for window in (list a b both elsewhere orphan padded embedded)
                       for connector in connectors
                       for cell = (showing-cell window wm)
                       for item = (find (window-identifier window) served
                                        :key (lambda (item) (item-field item "identifier"))
                                        :test #'equal)
                       do (is (equal (or connector 'null) (item-field item "output"))
                              "~S" window)
                          (is (equal connector
                                     (live-window-facts-output
                                      (cdr (assoc window facts :test #'eq)))))
                          (is (equal connector
                                     (and cell (monitor-connector (cell-monitor wm cell)))))))))
        (is-shown-on "DP-1" "DP-2" "DP-1" nil nil nil "DP-2")
        (use-other-display wm)
        (is-shown-on "DP-1" "DP-2" "DP-2" nil nil nil "DP-2")
        (show-on wm (find-context wm "pad") "DP-2")
        (hold wm "web" "DP-2")
        (is-shown-on "DP-1" nil "DP-1" "DP-2" nil "DP-2" nil)))))

(test the-pads-query-lists-a-pads-windows-on-every-monitor
  (let* ((f (identified-window "f"))
         (wm (register-windows (two-monitor-wm) f)))
    (add-floats (cell-of wm (ensure-pad "pad" wm) "DP-2") (floats-in-box f))
    (is (equal '("f") (array-list (item-field (first (served-items wm "pads"))
                                              "windows"))))))

;;; Arrivals, by cell

(test a-window-arriving-in-a-cell-of-another-monitor-is-remembered-there-alone
  (let* ((f (identified-window "f"))
         (wm (register-windows (two-monitor-wm) f))
         (seat (first (wm-seats wm)))
         (cell (cell-of wm (current-context wm) "DP-2")))
    (add-floats cell (floats-in-box f))
    (window-arrived wm seat f cell :focus nil)
    (is (equal (list cell)
               (remove-if-not (lambda (each) (member f (seat-focus-history seat each)))
                              (wm-cells wm))))))

(test a-cell-is-planned-in-the-area-of-its-own-monitor
  (let* ((wm (two-monitor-wm))
         (far (cell-of wm (current-context wm) "DP-2")))
    (is (equalp (rect 100 0 200 100) (plan-inputs-area (plan-inputs wm far))))
    (setf (monitor-output (monitor-on wm "DP-2")) nil)
    (is (null (plan-inputs-area (plan-inputs wm far)))
        "a monitor that is not connected has no area")))

;;; While the WM is held

(test a-monitor-added-while-held-takes-the-default-rule-of-the-release
  (let* ((*default-rule* 'share-h)
         (wm (make-test-wm :held-p t))
         (monitor (add-monitor wm)))
    (let ((*default-rule* 'run-h)
          (*wm* wm))
      (release-restore wm))
    (dolist (context (all-contexts wm))
      (is (eq 'run-h (container-rule (cell-tree (context-cell context monitor))))))))

;;; The order of use

(test use-monitor-makes-a-monitor-the-one-used-last-and-the-contexts-last
  (let* ((wm (two-monitor-wm))
         (dp-1 (monitor-on wm "DP-1"))
         (dp-2 (monitor-on wm "DP-2")))
    (use-monitor wm dp-2)
    (is (equal (list dp-2 dp-1) (wm-monitors wm)))
    (is (eq dp-2 (orrery.wm::context-last-monitor (current-context wm))))))

(test use-monitor-writes-the-last-monitor-of-the-context-the-monitor-holds
  (let* ((wm (two-monitor-wm :contexts '((:name "other"))))
         (dp-2 (monitor-on wm "DP-2"))
         (shared (current-context wm))
         (held (find-context wm "other"))
         (order (copy-list (orrery.wm::wm-contexts wm))))
    (setf (monitor-held-context dp-2) held)
    (use-monitor wm dp-2)
    (is (eq dp-2 (orrery.wm::context-last-monitor held)))
    (is (null (orrery.wm::context-last-monitor shared)))
    (is (equal order (orrery.wm::wm-contexts wm)) "no context was raised")))

;;; Where a window lands

(test landing-monitor-takes-the-first-that-would-show-the-context
  ;; (LABEL &key CONTEXT HELD LAST UNPLUGGED ORDER EXPECT): from DP-1, for CONTEXT, with
  ;; HELD, (display . context name), LAST the context's last-monitor, UNPLUGGED one, and the
  ;; displays in order of use as ORDER.
  (loop for (label . row)
          in '((:from-qualifies :expect "DP-1")
               (:from-held-on-this-context :held (("DP-1" . "here")) :last "DP-2" :expect "DP-1")
               (:from-held-last-qualifies
                :held (("DP-1" . "other")) :last "DP-3" :expect "DP-3")
               (:last-held-most-recent-that-qualifies
                :held (("DP-1" . "other") ("DP-2" . "other")) :last "DP-2" :expect "DP-3")
               (:last-unplugged :held (("DP-1" . "other")) :last "DP-2" :unplugged "DP-2"
                :expect "DP-3")
               (:most-recent-first :held (("DP-1" . "other")) :order ("DP-3" "DP-2" "DP-1")
                :expect "DP-3")
               (:from-unplugged :unplugged "DP-1" :expect "DP-2")
               (:overlay :context :pins :held (("DP-1" . "other")) :expect "DP-1")
               (:none-qualifies
                :held (("DP-1" . "other") ("DP-2" . "other") ("DP-3" . "other"))
                :expect "DP-1")
               (:none-qualifies-off-the-focused-display
                :held (("DP-1" . "other") ("DP-2" . "other") ("DP-3" . "other"))
                :order ("DP-2" "DP-1" "DP-3") :expect "DP-1"))
        do (destructuring-bind (&key (context :here) held last unplugged order expect) row
             (let ((wm (make-test-wm
                        :outputs '(("DP-1" (0 0 100 100)) ("DP-2" (100 0 100 100))
                                   ("DP-3" (200 0 100 100)))
                        :contexts '((:name "other")))))
               (name-context wm (current-context wm) "here")
               (let ((target (if (eq context :pins)
                                 (pinned-context wm)
                                 (current-context wm)))
                     (from (monitor-on wm "DP-1")))
                 (loop for (connector . name) in held
                       do (setf (monitor-held-context (monitor-on wm connector))
                                (find-context wm name)))
                 (when last
                   (setf (orrery.wm::context-last-monitor target) (monitor-on wm last)))
                 (when unplugged
                   (setf (monitor-output (monitor-on wm unplugged)) nil))
                 (when order
                   (setf (wm-monitors wm)
                         (mapcar (lambda (connector) (monitor-on wm connector)) order)))
                 (is (eq (monitor-on wm expect) (landing-monitor target from wm))
                     "~A" label))))))

(test a-window-of-a-wm-with-no-output-lands-on-its-one-monitor
  (let* ((wm (make-test-wm))
         (monitor (first (wm-monitors wm))))
    (is (eq monitor (landing-monitor (current-context wm) monitor wm)))))
