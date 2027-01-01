;;;; Displays that come and go: what SETTLE-MONITORS does to a WM. The tests go through
;;;; UNPLUG, ANNOUNCE, IDENTIFY and PLUG, which check after every settling what holds of any
;;;; settled WM (SETTLED-FAULT), so a test states only what is its own. See SL-058's design
;;;; § Displays come and go. What moves is decided on trees alone in t/displacement-model.lisp.

(in-package #:orrery/tests)

(def-suite* displacement :in :unit)

;;; The check itself

(test the-check-of-a-settled-wm-finds-each-fault
  ;; (FAULT BREAK): what the check says of a WM of two displays once BREAK, called with the
  ;; WM, its seat, its two cells and the window each has, has broken it.
  (loop for (fault break)
          in (list
              (list "a window is in no cell"
                    (lambda (wm seat near far a b)
                      (declare (ignore wm seat far b))
                      (cell-remove-windows near (list a))))
              (list "a cell holds a leaf twice"
                    (lambda (wm seat near far a b)
                      (declare (ignore wm seat far b))
                      (add-floats near (floats-in-box a))))
              (list "two containers have one id"
                    (lambda (wm seat near far a b)
                      (declare (ignore wm seat a))
                      (edit-tree far (constantly (cell-tree near)))
                      (add-floats far (floats-in-box b))))
              (list "a context has not one cell for each monitor"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat near far a b))
                      (alexandria:removef (orrery.wm::context-cells (trailing-context wm))
                                          (monitor-on wm "DP-2") :key #'car)))
              (list "the hosts go round"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat near far a b))
                      (leave-hosted wm "DP-2" "DP-1")
                      (setf (monitor-host (monitor-on wm "DP-1")) (monitor-on wm "DP-2"))))
              (list "a monitor with a host holds a leaf"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat near far a b))
                      (leave-hosted wm "DP-2" "DP-1")))
              (list "the primary seat's cell is not on the focused monitor"
                    (lambda (wm seat near far a b)
                      (declare (ignore near b))
                      (setf (seat-focus seat far wm) a)
                      (use-other-display wm)))
              (list "a second settling changes something"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat far a))
                      (setf (cell-guests near)
                            (list (guest b (list (monitor-id (monitor-on wm "DP-1"))))))))
              (list "a monitor without a host has a displacement"
                    (lambda (wm seat near far a b)
                      (declare (ignore wm seat a b))
                      (setf (cell-displacement near) (displacement (cell-tree far) '()))))
              (list "a guest is owed to a monitor without a displacement"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat far b))
                      (setf (cell-guests near)
                            (list (guest a (list (monitor-id (monitor-on wm "DP-2"))))))))
              (list "its file is refused"
                    (lambda (wm seat near far a b)
                      (declare (ignore seat near far b))
                      (dolist (connector '("DP-1" "DP-2"))
                        (add-floats (cell-of wm (pinned-context wm) connector)
                                    (floats-in-box a)))))
              (list "its file makes another after a restart"
                    ;; a window remembered where nothing shows it, and no embed ever did
                    (lambda (wm seat near far a b)
                      (declare (ignore far a))
                      (setf (seat-focus seat near wm) b)))
              (list "its file makes another after a restart"
                    ;; an embed of a context there is not
                    (lambda (wm seat near far a b)
                      (declare (ignore seat far a b))
                      (tile-last near (embed "zzzzzz" (monitor-id (monitor-on wm "DP-1")))))))
        do (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (let* ((*wm* wm)
                    (held (held-leaves-of wm)))
               (is (null (settled-fault wm :held held)) "fixture: ~S"
                   (settled-fault wm :held held))
               (funcall break wm seat near far a b)
               (let ((found (settled-fault wm :held held)))
                 (is (eql 0 (search fault found)) "~A: ~S" fault found)))))
  (let* ((wm (make-test-wm :outputs *two-outputs* :contexts '((:name "web"))))
         (*wm* wm)
         (cell (cell-of wm)))
    (tile-last cell (embed-of wm "web" "DP-1"))
    (let ((held (held-leaves-of wm)))
      (cell-remove-windows cell (tree-embeds (cell-tree cell)))
      (is (equal "an embed is in no cell" (settled-fault wm :held held)))))
  (is (equal "the settling failed" (settled-fault (two-display-wm) :settled-p nil))))

;;; What moves, and comes back

(defparameter *three-outputs*
  (append *two-outputs* '(("DP-3" (300 0 100 100))))
  "Three displays side by side, as MAKE-TEST-WM's :OUTPUTS takes them.")

(defun wm-on-displays (&rest places)
  "A WM on a connected display for each of PLACES, (CONNECTOR NAME...), the first focused:
its current context tiles on each the windows of those NAMES, in a SHARE-H."
  (let* ((windows (apply #'adopted-windows
                         (remove-duplicates (loop for (nil . names) in places append names)
                                            :from-end t)))
         (wm (apply #'register-windows
                    (make-test-wm
                     :tree (list 'share-h nil)
                     :outputs (loop for (connector) in places
                                    collect (assoc connector *three-outputs* :test #'equal)))
                    windows)))
    (loop for (connector . names) in places
          for cell = (cell-of wm (current-context wm) connector)
          do (edit-tree cell (constantly (tree-of '(share-h ()))))
             (apply #'tile-last cell (mapcar (lambda (name) (called wm name)) names)))
    wm))

(defun on-display (wm connector &optional (context (current-context wm)))
  "What CONTEXT of WM has on the display on CONNECTOR, tiles and then floats: each window by
its name, or as (NAME CONNECTOR...) when it is owed to those displays."
  (let* ((cell (cell-of wm context connector))
         (contents (orrery.wm::cell-contents cell)))
    (mapcar (lambda (leaf)
              (let ((name (if (embed-p leaf) :embed (window-proxy leaf)))
                    (guest (find leaf (cell-guests cell)
                                 :key #'guest-leaf :test #'same-leaf-p)))
                (if guest
                    (cons name (mapcar (lambda (id) (monitor-connector (monitor-by-id wm id)))
                                       (guest-owed-to guest)))
                    name)))
            (contents-leaves contents))))

(defun is-on-displays (wm &rest expected)
  "Check what the current context of WM has on each display (ON-DISPLAY): EXPECTED, lists of
\(CONNECTOR HELD...)."
  (loop for (connector . held) in expected
        do (is (equal held (on-display wm connector)) "on ~A: ~S, not ~S"
               connector (on-display wm connector) held)))

;; The worked table of the design: A is DP-1, B is DP-2 and C is DP-3.
(defun worked-wm ()
  (wm-on-displays '("DP-1" :w :s :t) '("DP-2" :s) '("DP-3" :t)))

(defun is-the-worked-table-at-first (wm)
  (is-on-displays wm '("DP-1" :w :s :t) '("DP-2" :s) '("DP-3" :t)))

(defun is-the-worked-table-with-two-away (wm)
  (is-on-displays wm '("DP-1") '("DP-2")
                  '("DP-3" (:t "DP-3" "DP-1") (:s "DP-2" "DP-1") (:w "DP-1"))))

(test the-worked-table
  (loop for returns
          in '((("DP-2" ("DP-1") ("DP-2" (:s "DP-2" "DP-1") (:w "DP-1") (:t "DP-1"))
                 ("DP-3" :t))
                ("DP-1" ("DP-1" :w :s :t) ("DP-2" :s) ("DP-3" :t)))
               (("DP-1" ("DP-1" :w :s :t) ("DP-2") ("DP-3" :t (:s "DP-2")))
                ("DP-2" ("DP-1" :w :s :t) ("DP-2" :s) ("DP-3" :t))))
        do (let ((wm (worked-wm)))
             (is-the-worked-table-at-first wm)
             (unplug wm "DP-1")
             (is-on-displays wm '("DP-1") '("DP-3" :t)
                             '("DP-2" (:s "DP-2" "DP-1") (:w "DP-1") (:t "DP-1")))
             (unplug wm "DP-2")
             (is-the-worked-table-with-two-away wm)
             (loop for (connector . held) in returns
                   do (plug wm connector)
                      (apply #'is-on-displays wm held)))))

(test displays-that-return-in-one-step-each-take-their-own-in-any-order
  ;; A's windows are on B, whose windows are on C. The order of the monitors, and that of
  ;; the outputs, must not matter.
  (dolist (monitors '(("DP-3" "DP-1" "DP-2") ("DP-3" "DP-2" "DP-1")))
    (dolist (outputs (list #'identity #'reverse))
      (let ((wm (worked-wm)))
        (unplug wm "DP-1")
        (unplug wm "DP-2")
        (is-the-worked-table-with-two-away wm)
        (setf (wm-monitors wm) (mapcar (lambda (connector) (monitor-on wm connector))
                                       monitors))
        (dolist (connector '("DP-1" "DP-2"))
          (announce wm connector))
        (setf (wm-outputs wm) (funcall outputs (wm-outputs wm)))
        (identify wm "DP-1" "DP-2")
        (is-the-worked-table-at-first wm)
        (is (null (remove nil (mapcar #'monitor-host (wm-monitors wm)))))
        (is (null (remove nil (mapcar #'cell-displacement (wm-cells wm)))))))))

(test displays-that-go-in-one-step-have-one-host
  (let ((wm (worked-wm)))
    (unplug wm "DP-1" "DP-2")
    (is-on-displays wm '("DP-1") '("DP-2")
                    '("DP-3" (:t "DP-3" "DP-1") (:w "DP-1") (:s "DP-1" "DP-2")))
    (plug wm "DP-2")
    (plug wm "DP-1")
    (is-the-worked-table-at-first wm)))

(test a-display-comes-back-as-it-was
  ;; its trees with their ids and marks, and its floats in their boxes
  (destructuring-bind (a b c f) (adopted-windows :a :b :c :f)
    (let* ((wm (register-windows
                (two-monitor-wm :tree `(tabbed () ,a (share-v () ,b (,c 2)))
                                :floating (floats-in-box f))
                a b c f))
           (cell (cell-of wm (current-context wm) "DP-1"))
           (tree (cell-tree cell))
           (floating (cell-floating cell)))
      (unplug wm "DP-1")
      (is-on-displays wm '("DP-1") '("DP-2" (:a "DP-1") (:b "DP-1") (:c "DP-1") (:f "DP-1")))
      (is (equal (container-id tree) (container-id (cell-tree cell))))
      (is (eq (container-rule tree) (container-rule (cell-tree cell))))
      (plug wm "DP-1")
      (is (equalp tree (cell-tree cell)))
      (is (equalp floating (cell-floating cell)))
      (is-on-displays wm '("DP-2")))))

(test a-cell-with-nothing-is-not-written
  (multiple-value-bind (wm seat near far) (two-display-wm)
    (declare (ignore seat near))
    (let* ((blank (trailing-context wm))
           (before (mapcar #'cell-tree (cells-of blank))))
      (cell-remove-windows far (cell-windows far))
      (let ((tree (cell-tree far)))
        (unplug wm "DP-2")
        (is (eq tree (cell-tree far))))
      (is (every #'eq before (mapcar #'cell-tree (cells-of blank))))
      (is (notany #'cell-displacement (wm-cells wm))))))

(test every-context-moves-and-comes-back
  "REQ-018: removing a display moves its windows to another, in the same context."
  ;; one that is not shown, the pins, a pad, and an embed
  (destructuring-bind (a b p q) (adopted-windows :a :b :p :q)
    (let* ((wm (register-windows
                (make-pad-wm :pad "app" :pads '() :pinned '() :outputs *two-outputs*
                             :tree (list 'share-h nil a) :focus (list a))
                a b p q))
           (other (trailing-context wm))
           (pad (find-context wm "app"))
           (embed (embed-of wm other "DP-2")))
      (tile-last (cell-of wm other "DP-2") b)
      (add-floats (cell-of wm pad "DP-2") (floats-in-box p))
      (add-floats (cell-of wm (pinned-context wm) "DP-2") (floats-in-box q))
      (tile-last (cell-of wm (current-context wm) "DP-2") embed)
      (orrery.wm::tidy-contexts wm)
      (flet ((is-held (near far)
               (loop for (context name) in `((,other :b) (,pad :p) (,(pinned-context wm) :q)
                                             (,(current-context wm) :embed))
                     do (flet ((named (connector)
                                 (let ((held (on-display wm connector context)))
                                   (or (find name held)
                                       (find name held :test #'eql
                                                       :key (lambda (form)
                                                              (and (consp form)
                                                                   (first form))))))))
                          (is (equal (and near (list name "DP-2")) (named "DP-1")))
                          (is (equal (and far name) (named "DP-2")))))))
        (is-held nil t)
        (unplug wm "DP-2")
        (is-held t nil)
        (plug wm "DP-2")
        (is-held nil t)))))

(test a-window-of-an-overlay-owed-to-two-displays-comes-back-to-one
  ;; only a restart file owes such a window to two, so the cells are written by hand
  (dolist (overlay '(:pinned :pad))
    (loop for order in '(("DP-1" "DP-2") ("DP-2" "DP-1"))
          do (destructuring-bind (p q) (adopted-windows :p :q)
               (let* ((wm (register-windows
                           (make-pad-wm :pad "app" :pads '() :pinned '()
                                        :outputs *three-outputs*)
                           p q))
                      (context (if (eq overlay :pad)
                                   (find-context wm "app")
                                   (pinned-context wm)))
                      (ids (mapcar (lambda (connector) (monitor-id (monitor-on wm connector)))
                                   order)))
                 (add-floats (cell-of wm context "DP-1") (floats-in-box p))
                 (add-floats (cell-of wm context "DP-2") (floats-in-box q))
                 (unplug wm "DP-1" "DP-2")
                 (let ((away (cell-displacement (cell-of wm context "DP-1")))
                       (host (cell-of wm context "DP-3")))
                   (setf (cell-displacement (cell-of wm context "DP-2")) away
                         (cell-guests host) (list (guest p ids))))
                 (dolist (connector order)
                   (plug wm connector))
                 (is (equal 1 (length (window-cells wm p))) "~A ~A" overlay order))))))

(test a-container-that-is-live-elsewhere-comes-back-with-a-new-id
  (loop for put in (list (lambda (cell group c)
                           (tile-last cell (orrery.model::tree-remove-windows group (list c))))
                         ;; whole: a float of one window is no container
                         (lambda (cell group c)
                           (declare (ignore c))
                           (add-floats cell (floats-in-box (list group)))))
        do (destructuring-bind (a b c) (adopted-windows :a :b :c)
             (let* ((wm (register-windows
                         (two-monitor-wm :tree `(share-h () ,a (tabbed () ,b ,c))) a b c))
                    (home (cell-of wm (current-context wm) "DP-1"))
                    (group (child-item (second (container-children (cell-tree home))))))
               (unplug wm "DP-1")
               ;; as a container moved to another context keeps its id
               (funcall put (cell-of wm (trailing-context wm) "DP-2") group c)
               (plug wm "DP-1")
               (is-on-displays wm '("DP-1" :a :b :c))
               (is (not (find (container-id group) (container-ids-of home) :test #'equal)))))))

;;; What the seats remember

(test the-focus-history-goes-with-the-windows-and-comes-back
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (let ((c (first (adopted-windows :c))))
      (register-also wm c)
      (tile-last far c)
      (tile-last near c)
      (focus-in-order seat near (list a) wm)
      (focus-in-order seat far (list c b) wm)
      (let ((before (seat-stored-history seat)))
        (unplug wm "DP-2")
        (is (equal (list (occurrence near b) (occurrence near c) (occurrence near a))
                   (seat-stored-history seat)))
        (is (eq b (keyboard-focus seat wm)))
        (plug wm "DP-2")
        (is (equal before (remove (occurrence near c) (seat-stored-history seat)
                                  :test #'equal)))
        (is (member (occurrence near c) (seat-stored-history seat) :test #'equal)
            "the host keeps c, so it is remembered there too")
        (is (eq b (keyboard-focus seat wm)))))))

(test a-window-two-displays-hold-is-remembered-as-recently-as-it-was-used-on-either
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (tile-last near b)
    (focus-in-order seat near (list b a) wm)
    (focus-in-order seat far (list b) wm)
    (unplug wm "DP-2")
    (is (equal (list (occurrence near b) (occurrence near a)) (seat-stored-history seat)))))

(test a-seat-gives-up-a-cell-no-context-has-any-more
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm) (two-display-wm :seats (list (make-seat :seat) second))
      (setf (seat-stored-cell second wm) (make-cell :minter (alphabet-minter)))
      (unplug wm "DP-2")
      (is (null (seat-stored-cell second))))))

(test a-window-an-embed-shows-is-remembered-where-the-embed-is
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore a b))
    (let ((c (first (adopted-windows :c)))
          (other (trailing-context wm)))
      (register-also wm c)
      (tile-last (cell-of wm other "DP-1") c)
      (tile-last far (embed-of wm other "DP-1"))
      (orrery.wm::tidy-contexts wm)
      (focus-in-order seat far (list c) wm)
      (unplug wm "DP-2")
      (is (equal (list (occurrence near c)) (seat-stored-history seat)))
      (plug wm "DP-2")
      (is (equal (list (occurrence far c)) (seat-stored-history seat))))))

;;; The keyboard, the gestures and the wait

(test the-keyboard-goes-to-the-focused-display-and-back-with-the-one-that-returns
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore near))
    (focus-in-order seat (cell-of wm) (list a) wm)
    (focus-in-order seat far (list b) wm)
    (let ((order (wm-monitors wm)))
      (unplug wm "DP-2")
      (is (equal "DP-1" (monitor-connector (focused-monitor wm))))
      (is (null (seat-stored-cell seat)))
      (is (equal order (wm-monitors wm)) "the order of use was written")
      (plug wm "DP-2")
      (is (eq far (presented-cell wm)))
      (is (eq b (keyboard-focus seat wm))))))

(test with-no-display-nothing-moves-and-no-seat-gives-up-its-cell
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :seat) second))
      (focus-in-order seat near (list a) wm)
      (setf (seat-focus second far wm) b)
      (unplug wm "DP-1" "DP-2")
      (is-on-displays wm '("DP-1" :a) '("DP-2" :b))
      (is (eq near (seat-stored-cell seat)))
      (is (eq far (seat-stored-cell second)))
      ;; one comes back: the other's windows go there
      (plug wm "DP-2")
      (is-on-displays wm '("DP-1") '("DP-2" :b (:a "DP-1"))))))

(test another-seat-gives-up-a-cell-of-a-display-that-went-even-while-one-waits
  (dolist (waiting '(nil t))
    (let ((second (make-seat :second)))
      (multiple-value-bind (wm seat near far a b)
          (two-display-wm :seats (list (make-seat :seat) second))
        (focus-in-order seat near (list a) wm)
        (setf (seat-focus second far wm) b)
        (when waiting
          (announce wm "DP-3"))
        (unplug wm "DP-2")
        (is (eq near (seat-stored-cell seat)))
        (is (null (seat-stored-cell second)) "waiting ~A" waiting)))))

(test nothing-moves-while-an-output-has-not-said-which-display-it-is
  ;; (SAID RECT): what it lacks, its identity or its size.
  (loop for (identified rect) in '((nil (100 0 200 100)) (t (100 0 0 100)) (t (100 0 200 0)))
        do (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (declare (ignore near a))
             (focus-in-order seat far (list b) wm)
             (let ((output (announce wm "DP-3" :rect rect)))
               (if identified
                   (identify wm "DP-3")
                   (settle-displays wm))
               (unplug wm "DP-2")
               (is-on-displays wm '("DP-1" :a) '("DP-2" :b))
               (is (eq far (seat-stored-cell seat)) "the pointer was dropped")
               (setf (orrery.wm::output-width output) 100
                     (orrery.wm::output-height output) 100)
               (identify wm "DP-3")
               (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-2") '("DP-3"))
               (is (null (seat-stored-cell seat)))))))

(test an-output-that-goes-without-saying-which-display-it-is-ends-the-wait
  (multiple-value-bind (wm) (two-display-wm)
    (announce wm "DP-3")
    (unplug wm "DP-2")
    (is-on-displays wm '("DP-1" :a) '("DP-2" :b))
    (unplug wm "DP-3")
    (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-2"))))

(test the-keyboard-in-a-pad-is-there-once-its-display-has-said-which-it-is
  ;; as after a restart, with the other display identified first
  (destructuring-bind (p) (adopted-windows :p)
    (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
      (show-on wm pad "DP-2")
      (let ((cell (cell-of wm pad "DP-2")))
        (focus-in-order seat cell (list p) wm)
        (unplug wm "DP-1" "DP-2")
        (announce wm "DP-1")
        (announce wm "DP-2")
        (identify wm "DP-1")
        (is (eq cell (seat-stored-cell seat)))
        (identify wm "DP-2")
        (is (eq cell (seat-stored-cell seat)))
        (is (eq p (keyboard-focus seat wm)))))))

(test a-switch-that-previews-a-window-that-moves-is-ended
  ;; (LABEL BEFORE EVENT ENDED-P): what happens before the preview of b, which DP-2 has, and
  ;; what may end it.
  (loop for (label before event ended-p)
          in (list (list "its display goes" (constantly nil)
                         (lambda (wm) (unplug wm "DP-2")) t)
                   (list "the other goes" (constantly nil)
                         (lambda (wm) (unplug wm "DP-1")) nil)
                   (list "its display returns" (lambda (wm) (unplug wm "DP-2"))
                         (lambda (wm) (plug wm "DP-2")) t))
        do (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (focus-in-order seat far (list b) wm)
             (focus-in-order seat near (list a) wm)
             (funcall before wm)
             (start-previewing wm seat :switch :b)
             (funcall event wm)
             (is (eq ended-p (null (seat-switch seat))) "~A" label))))

(test a-settling-ends-a-switch-to-a-window-out-of-sight-only-when-it-moves-something
  ;; as any write to what is shown does
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore far))
    (announce wm "DP-3")
    (unplug wm "DP-2")
    (enter-mode seat '*test-release-keymap* (switch-over (list a b) near))
    (is (null (pending-candidate seat wm)) "fixture: the candidate resolves")
    (let ((switch (seat-switch seat)))
      (settle-displays wm)
      (is (eq switch (seat-switch seat)))
      ;; the wait ends, and b moves
      (unplug wm "DP-3")
      (is (null (seat-switch seat))))))

(test the-primary-seat-gives-up-a-cell-that-is-not-on-the-focused-display
  (multiple-value-bind (wm seat near) (two-display-wm)
    (setf (seat-stored-cell seat wm) near)
    (settle-displays wm)
    (is (eq near (seat-stored-cell seat)))
    (use-other-display wm)
    (settle-displays wm)
    (is (null (seat-stored-cell seat)))))

;;; What is no longer needed

(defun is-readable-when-saved (wm label)
  "Check that what WM would save now, before its displays settle again, is a restart file that
is not refused. It may owe what the restored WM no longer does."
  (let* ((*wm* wm)
         (fault (saved-fault wm)))
    (is (not (eql 0 (search "its file is refused" fault))) "~A: ~A" label fault)))

(test what-nothing-is-owed-to-is-dropped
  ;; (LABEL LEAVE GUESTS AWAY-P): what LEAVE does with b, which DP-1 owes to DP-2; the guests
  ;; of DP-1's cell then, and whether DP-2's cell keeps its record.
  (loop for (label leave kept-p)
          in (list (list "nothing" (constantly nil) t)
                   (list "closed" (lambda (wm b)
                                    (setf (window-closed-p b) t)
                                    (reap-sent wm))
                         nil)
                   (list "detached" (lambda (wm b)
                                      (run-command wm #'detach-window b (current-context wm)))
                         nil)
                   (list "moved away" (lambda (wm b)
                                        (run-command wm #'move-window b (trailing-context wm)))
                         nil))
        do (with-manage-config
             (multiple-value-bind (wm seat near far a b) (two-display-wm)
               (focus-in-order seat near (list a) wm)
               (unplug wm "DP-2")
               (funcall leave wm b)
               (is-readable-when-saved wm label)
               (if (window-closed-p b)
                   (let ((*wm* wm)) (is-true (settle-monitors wm)))
                   (settle-displays wm))
               (is (eq kept-p (and (cell-guests near) t)) "~A" label)
               (is (eq kept-p (and (cell-displacement far) t)) "~A" label)
               (is (eq kept-p (and (known-monitor wm "DP-2") t)) "~A" label)))))

(test a-record-is-dropped-while-another-display-is-still-owed
  (let ((wm (wm-on-displays '("DP-1" :w) '("DP-2" :s) '("DP-3" :t))))
    (unplug wm "DP-1" "DP-2")
    (let ((*wm* wm))
      (run-command wm #'detach-window (called wm :w) (current-context wm)))
    (settle-displays wm)
    (is-false (cell-displacement (cell-of wm (current-context wm) "DP-1")))
    (is-true (cell-displacement (cell-of wm (current-context wm) "DP-2")))))

(test a-record-is-kept-while-one-hosted-through-its-display-needs-it
  ;; DP-1's w is on DP-3 through DP-2, whose own s is closed there.
  (let ((wm (wm-on-displays '("DP-1" :w) '("DP-2" :s) '("DP-3" :t))))
    (unplug wm "DP-1")
    (unplug wm "DP-2")
    (let ((*wm* wm))
      (run-command wm #'detach-window (called wm :s) (current-context wm)))
    (settle-displays wm)
    (is-true (cell-displacement (cell-of wm (current-context wm) "DP-2")))
    (plug wm "DP-2")
    (is-on-displays wm '("DP-1") '("DP-2" (:w "DP-1")) '("DP-3" :t))
    (plug wm "DP-1")
    (is-on-displays wm '("DP-1" :w) '("DP-2") '("DP-3" :t))))

(test a-display-back-while-another-is-hosted-through-it-keeps-no-record
  ;; DP-3's d is on DP-1, whose group then goes to DP-2 with its id: a record of it left at
  ;; DP-1 would give two containers that id once DP-1's cells are recorded again
  (let* ((wm (wm-on-displays '("DP-1" :a :x :y) '("DP-2" :b) '("DP-3" :d)))
         (home (cell-of wm (current-context wm) "DP-1"))
         (away (cell-of wm (current-context wm) "DP-2"))
         (group (tree-of `(tabbed () ,(called wm :x) ,(called wm :y)))))
    (edit-tree home (constantly (tree-of `(share-h () ,(called wm :a) ,group))))
    (unplug wm "DP-3")
    (unplug wm "DP-1")
    (plug wm "DP-1")
    (let ((*wm* wm))
      (run-command wm #'orrery.wm::move-items-to-cell
                   wm (first (wm-seats wm))
                   (list (orrery.model::tree-container-of (cell-tree home) (called wm :x)))
                   away home))
    (unplug wm "DP-2")
    (plug wm "DP-2")
    (plug wm "DP-3")
    (is-on-displays wm '("DP-1" :a) '("DP-2" :b :x :y) '("DP-3" :d))))

(test a-debt-to-a-display-that-has-no-record-is-dropped
  ;; only a WM changed by hand, or a file, has one
  (loop for (label creditor) in '(("connected" "DP-2") ("empty and held" "DP-3") ("unknown" nil))
        do (let ((wm (wm-on-displays '("DP-1" :a) '("DP-2") '("DP-3"))))
             (hold wm (current-context wm) "DP-3")
             (unplug wm "DP-3")
             (setf (cell-guests (cell-of wm (current-context wm) "DP-1"))
                   (list (guest (called wm :a)
                                (list (if creditor
                                          (monitor-id (monitor-on wm creditor))
                                          "zzzzzz")))))
             (settle-displays wm)
             (is (equal '(:a) (on-display wm "DP-1")) "~A" label))))

(test a-display-with-no-host-takes-nothing-back
  ;; its record, left by hand, would otherwise replace what its cell holds; and what is owed
  ;; to it goes with it, in one settling
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore seat a))
    (setf (cell-displacement near) (displacement (cell-tree far) '())
          (cell-guests far) (list (guest b
                                         (list (monitor-id (monitor-on wm "DP-1"))))))
    (settle-displays wm)
    (is-on-displays wm '("DP-1" :a) '("DP-2" :b))
    (is (null (cell-displacement near)))))

(test a-display-whose-cell-holds-a-window-is-needed
  (let ((wm (two-display-wm)))
    (leave-hosted wm "DP-2" nil)
    (is-true (orrery.wm::monitor-needed-p wm (monitor-on wm "DP-2")))))

(test a-display-is-forgotten-once-nothing-needs-it
  ;; (LABEL NEED RELEASE): what makes the WM keep DP-2, empty and unplugged, and what ends it.
  (loop for (label need release)
          in (list
              (list "held"
                    (lambda (wm) (hold wm (current-context wm) "DP-2"))
                    (lambda (wm) (hold wm nil "DP-2")))
              (list "an embed shows its cell"
                    (lambda (wm) (tile-last (cell-of wm) (embed-of wm "web" "DP-2")))
                    (lambda (wm)
                      (cell-remove-windows (cell-of wm) (tree-embeds (cell-tree (cell-of wm))))))
              (list "a claim waits for it"
                    (lambda (wm)
                      (add-window-claim :notes (constantly t) (current-context wm)
                                        :wm wm :monitor (monitor-on wm "DP-2")))
                    (lambda (wm) (setf (orrery.wm::wm-window-claims wm) '())))
              (list "it is the host of another"
                    (lambda (wm)
                      (hold wm (current-context wm) "DP-3")
                      (use-monitor wm (monitor-on wm "DP-2"))
                      (unplug wm "DP-3"))
                    (lambda (wm) (hold wm nil "DP-3")))
              (list "it was used last"
                    (lambda (wm) (use-monitor wm (monitor-on wm "DP-2")))
                    (lambda (wm) (use-monitor wm (monitor-on wm "DP-1")))))
        do (with-manage-config
             (let ((wm (make-test-wm :outputs *three-outputs* :contexts '((:name "web")))))
               (funcall need wm)
               ;; nothing but the need keeps it
               (unless (equal label "it was used last")
                 (use-monitor wm (monitor-on wm "DP-1")))
               (unplug wm "DP-2")
               (is-true (known-monitor wm "DP-2") "~A" label)
               (funcall release wm)
               (settle-displays wm)
               (is (null (known-monitor wm "DP-2")) "~A, and then not" label)
               (is (equal "DP-1" (monitor-connector (first (wm-monitors wm)))))))))

(test no-display-is-forgotten-while-an-output-may-be-it
  (let ((wm (make-test-wm :outputs *three-outputs*)))
    (announce wm "HDMI-1")
    (unplug wm "DP-2")
    (is-true (known-monitor wm "DP-2"))
    (unplug wm "HDMI-1")
    (is (null (known-monitor wm "DP-2")))))

(test a-forgotten-display-leaves-nothing-behind
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :seat) second))
      (let ((context (current-context wm))
            (stale (occurrence far a)))
        (unplug wm "DP-2")
        (focus-in-order seat near (list a) wm)
        ;; whatever may still name a cell of DP-2, which goes with b
        (orrery.wm::replace-stored-history
         seat (append (seat-stored-history seat) (list stale)))
        (enter-mode seat '*test-release-keymap*
                    (start-switch (list (occurrence near a) stale)))
        (last-used-on wm context "DP-2")
        (last-used-on wm (trailing-context wm) "DP-1")
        (run-command wm #'detach-window b context)
        (setf (seat-stored-cell second wm) far)
        (let ((*wm* wm))
          (is-true (settle-monitors wm)))
        (is (null (known-monitor wm "DP-2")))
        (is (null (orrery.wm::context-last-monitor context)))
        (is (eq (monitor-on wm "DP-1")
                (orrery.wm::context-last-monitor (trailing-context wm))))
        (is (null (seat-stored-cell second)))
        (is (equal (list (occurrence near a)) (seat-stored-history seat)))
        (is (not (find far (switch-offered-occurrences seat) :key #'occurrence-cell)))
        (is (= 1 (length (cells-of context))))))))

;;; Nothing enters a cell of a display that is away

(defun hosted-wm ()
  "A WM whose DP-2 is unplugged, all that could lead a window there saying so: it was the
last display of the context \"web\", which tiles :C there, and the pad \"app\", which floats
:P, was shown there. Its current context has :A on DP-1 and :B, focused, from DP-2."
  (destructuring-bind (b c p) (adopted-windows :b :c :p)
    (multiple-value-bind (wm seat pad) (app-pad-wm :window p :contexts '((:name "web")))
      (register-also wm b c)
      (tile-last (cell-of wm (current-context wm) "DP-2") b)
      (tile-last (cell-of wm "web" "DP-2") c)
      (show-on wm pad "DP-2")
      (focus-in-order seat (cell-of wm (current-context wm) "DP-2") (list b) wm)
      (last-used-on wm "web" "DP-2")
      (unplug wm "DP-2")
      (focus-in-order seat (cell-of wm (current-context wm) "DP-1") (list b) wm)
      wm)))

(test no-window-enters-a-cell-of-a-display-that-is-away
  ;; (LABEL ENTER CONTEXT): ENTER puts a window in CONTEXT, or an embed, and answers it.
  (loop for (label enter context)
          in (list
              (list "a new window"
                    (lambda (wm) (prog1 (arriving-window wm "foot") (adopt-windows wm)))
                    #'current-context)
              (list "a claim"
                    (lambda (wm)
                      (add-window-claim :notes (constantly t) (find-context wm "web")
                                        :wm wm :monitor (monitor-on wm "DP-2"))
                      (prog1 (arriving-window wm "foot") (adopt-windows wm)))
                    "web")
              (list "a dialog"
                    (lambda (wm)
                      (let ((*new-window-floats-p* 'dialog-p))
                        (values (opened-dialog wm :parent (called wm :b)))))
                    #'current-context)
              (list "a move"
                    (lambda (wm)
                      (run-command wm #'move-to-context "web")
                      (called wm :b))
                    "web")
              (list "a move with the user"
                    (lambda (wm)
                      (run-command wm #'carry-to-context "web")
                      (called wm :b))
                    "web")
              (list "an attach"
                    (lambda (wm)
                      (run-command wm #'attach-window (called wm :b) "web")
                      (called wm :b))
                    "web")
              (list "a paste"
                    (lambda (wm)
                      (run-command wm #'copy-windows)
                      (run-command wm #'switch-context "web")
                      (run-command wm #'paste-windows)
                      (called wm :b))
                    "web")
              (list "a pin"
                    (lambda (wm) (run-command wm #'pin) (called wm :b))
                    #'pinned-context)
              (list "a pad"
                    (lambda (wm) (run-command wm #'send-to-pad "app") (called wm :b))
                    "app")
              (list "a pad that is shown"
                    (lambda (wm) (run-command wm #'carry-to-pad "app") (called wm :b))
                    "app")
              (list "an embed"
                    (lambda (wm)
                      (run-command wm #'embed-context "web")
                      (first (tree-embeds (cell-tree (cell-of wm)))))
                    #'current-context)
              (list "an embed of its own cell"
                    (lambda (wm)
                      (let ((far (monitor-id (monitor-on wm "DP-2"))))
                        (setf (orrery.wm::wm-copied-context-id wm)
                              (context-id (find-context wm "web"))
                              (orrery.wm::wm-copied-monitor-id wm) far)
                        (run-command wm #'paste-embed))
                      (first (tree-embeds (cell-tree (cell-of wm)))))
                    #'current-context))
        do (with-zero-style
             (with-manage-config
               (let* ((wm (hosted-wm))
                      (entered (funcall enter wm))
                      (context (if (functionp context) (funcall context wm) context))
                      (held (and entered
                                 (leaves-of (cell-of wm context "DP-1")))))
                 (is-true (member entered held) "~A did not enter the cell on view" label)
                 (is (null (hosted-leaves wm)) "~A" label)
                 (is-readable-when-saved wm label)
                 (settle-displays wm))))))

(test a-drop-on-a-display-that-goes-in-the-same-sequence-moves-nothing
  (with-drag-session
    (loop for (grabbed-at proposed-at dropped-at)
            in '(((1100 . 300) (1900 . 300) (1900 . 300))
                 ((1100 . 300) (1900 . 300) (900 . 300)))
          do (let* ((wm (two-display-grab-wm))
                    (seat (first (wm-seats wm)))
                    (far (cell-of wm (current-context wm) "DP-2")))
               (setf (seat-pointer-position seat) grabbed-at)
               (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
               (is (eq far (drag-cell (seat-drag seat))) "fixture: a carry elsewhere")
               (moved-sent wm seat proposed-at)
               (is-true (drag-proposal (seat-drag seat)) "fixture: nothing proposed")
               (let ((going nil))
                 (drop-sent wm seat dropped-at
                            (lambda ()
                              (unplug wm "DP-2")
                              (setf going (mapcar #'cell-tree (wm-cells wm)))))
                 (is (every #'eq going (mapcar #'cell-tree (wm-cells wm)))))
               (is (not (drag-p (seat-drag seat))))
               (settle-displays wm)))))

(test an-embed-whose-context-is-gone-does-not-come-back
  (let* ((wm (make-test-wm :outputs *two-outputs* :contexts '((:name "web"))))
         (far (cell-of wm (current-context wm) "DP-2")))
    (destructuring-bind (a) (adopted-windows :a)
      (register-windows wm a)
      (tile-last far a (embed-of wm "web" "DP-1"))
      (unplug wm "DP-2")
      (is-on-displays wm '("DP-1" (:a "DP-2") (:embed "DP-2")))
      (setf (orrery.wm::wm-contexts wm)
            (remove (find-context wm "web") (orrery.wm::wm-contexts wm)))
      (orrery.wm::tidy-contexts wm)
      (is-readable-when-saved wm "the context is gone")
      (plug wm "DP-2")
      (is-on-displays wm '("DP-1") '("DP-2" :a)))))

(test a-display-the-wm-has-not-met-gets-cells-and-its-names
  "REQ-018: a new display has an empty cell in every context."
  (let ((wm (two-display-wm)))
    (announce wm "HDMI-1" :description "a screen" :rect '(300 0 640 480))
    (identify wm "HDMI-1")
    (let ((monitor (monitor-on wm "HDMI-1")))
      (is (equal "a screen" (monitor-description monitor)))
      (is (equalp (rect 300 0 640 480) (monitor-area monitor)))
      (is (eq monitor (first (last (wm-monitors wm))))))
    (dolist (context (orrery.wm::all-contexts wm))
      (is (null (on-display wm "HDMI-1" context))
          "context ~A is not empty there" (context-id context)))
    ;; empty and not used yet, it is known again on any socket, which its name then is
    (let ((monitor (monitor-on wm "HDMI-1")))
      (unplug wm "HDMI-1")
      (plug wm "DP-3" :description "a screen")
      (is (eq monitor (monitor-on wm "DP-3"))))))

(test a-display-that-returns-on-another-socket-takes-its-windows
  (multiple-value-bind (wm) (two-display-wm)
    (setf (monitor-description (monitor-on wm "DP-2")) "a screen")
    (let ((far (monitor-on wm "DP-2")))
      (unplug wm "DP-2")
      (plug wm "HDMI-1" :description "a screen")
      (is (eq far (monitor-on wm "HDMI-1")))
      (is-on-displays wm '("DP-1" :a) '("HDMI-1" :b)))))

(test the-first-output-takes-the-monitor-that-was-no-display-yet
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (register-windows (make-test-wm :tree (list 'share-h nil a)
                                               :minter (alphabet-minter))
                                 a))
           (monitor (focused-monitor wm)))
      (plug wm "DP-1")
      (is (equal (list monitor) (wm-monitors wm)))
      (is (eq monitor (monitor-on wm "DP-1")))
      (is-on-displays wm '("DP-1" :a)))))

(test a-second-display-of-one-description-is-another
  (multiple-value-bind (wm) (two-display-wm)
    (setf (monitor-description (monitor-on wm "DP-2")) "a screen")
    (plug wm "HDMI-1" :description "a screen" :rect '(300 0 100 100))
    (is (= 3 (length (wm-monitors wm))))
    (is-on-displays wm '("DP-1" :a) '("DP-2" :b) '("HDMI-1"))))

(test displays-settle-with-no-seat
  (let ((wm (two-display-wm :seats '())))
    (unplug wm "DP-2")
    (is-on-displays wm '("DP-1" :a (:b "DP-2")))))

(test a-cell-whose-tiles-leave-has-no-plan-of-them-and-no-hint
  (with-zero-style
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore seat a))
      (arranged wm)
      (flet ((is-told (cell)
               (is (null (orrery.model::plan-windows (cell-plan cell))))
               (is (null (cell-hint cell)))))
        (set-hint far b :right)
        (unplug wm "DP-2")
        (is-told far)
        (arranged wm)
        (set-hint near b :right)
        (plug wm "DP-2")
        (is-told near)))))

;;; Coming and going, case by case

(defun group-in (cell)
  "The container last in the root of CELL's tree, where a display's tiles enter a host's."
  (child-item (first (last (container-children (cell-tree cell))))))

(test a-window-moved-within-the-hosts-layout-goes-home-to-its-old-place
  ;; (moved among the tiles, floated there, and a float tiled there)
  (with-zero-style
    (with-manage-config
      (destructuring-bind (a b c d f) (adopted-windows :a :b :c :d :f)
        (let* ((wm (register-windows
                    (two-monitor-wm :tree `(share-h () ,a (share-v () ,b ,c))
                                    :floating (floats-in-box f))
                    a b c d f))
               (home (cell-of wm (current-context wm) "DP-1"))
               (host (cell-of wm (current-context wm) "DP-2"))
               (tree (cell-tree home))
               (floating (cell-floating home)))
          (tile-last host d)
          (unplug wm "DP-1")
          (edit-tree host (lambda (tree)
                            (tree-insert (orrery.model::tree-remove-windows tree (list c))
                                         c :first)))
          (let ((*wm* wm))
            (is-true (orrery.wm::toggle-floating-in-cell wm nil (list b) host))
            (is-true (orrery.wm::toggle-floating-in-cell wm nil (list f) host)))
          (plug wm "DP-1")
          (is (equalp tree (cell-tree home)))
          (is (equalp floating (cell-floating home)))
          (is-on-displays wm '("DP-2" :d)))))))

(test a-strips-columns-are-a-row-of-shares-while-away-and-the-strip-is-back-after
  (destructuring-bind (a b d) (adopted-windows :a :b :d)
    (let* ((wm (register-windows (two-monitor-wm :tree `(run-h () ,a (,b 1 1/3))) a b d))
           (home (cell-of wm (current-context wm) "DP-1"))
           (host (cell-of wm (current-context wm) "DP-2"))
           (strip (cell-tree home)))
      (tile-last host d)
      (unplug wm "DP-1")
      (is (eq 'share-h (container-rule (group-in host))))
      (is-on-displays wm '("DP-2" :d (:a "DP-1") (:b "DP-1")))
      (plug wm "DP-1")
      (is (equalp strip (cell-tree home))))))

;; what a blank display keeps of its own while it shows another's layout: a rule as a param's
;; value, and params of a rule its root had before
(defparameter *own-params*
  '(:master-stack (:ratio 3/5) :run-h (:column-rule tabbed)))

(defun strip-beside-a-blank-display ()
  "A WM a restart file can hold: on DP-1 a strip of \"a\", \"b\" and a container of \"c\", and on
DP-2 no window, in a root of its own rule and *OWN-PARAMS*: (values WM STRIP BLANK), the two
trees."
  (let* ((mint (alphabet-minter))
         (windows (mapcar (lambda (name) (snapshot-window mint name)) '("a" "b" "c"))))
    (destructuring-bind (a b c) windows
      (let* ((wm (apply #'register-windows
                        (two-monitor-wm :minter mint
                                        :tree `(run-h (:width 1/2) ,a (,b 1 1/3) (tabbed () ,c)))
                        windows))
             (far (cell-of wm (current-context wm) "DP-2")))
        (edit-tree far (constantly (container 'master-stack :params *own-params*)))
        (values wm (cell-tree (cell-of wm (current-context wm) "DP-1")) (cell-tree far))))))

(defun layout-on (wm connector)
  "The layout WM's current context has on the display on CONNECTOR: the literal of its tree,
each window by its identifier."
  (labels ((named (form)
             (typecase form
               (orrery.wm::window (window-identifier form))
               (cons (mapcar #'named form))
               (t form))))
    (named (tree-form (cell-tree (cell-of wm (current-context wm) connector))))))

(test a-layout-stays-whole-when-both-displays-are-on-for-a-moment
  (multiple-value-bind (wm strip blank) (strip-beside-a-blank-display)
    (let ((home (cell-of wm (current-context wm) "DP-1"))
          (host (cell-of wm (current-context wm) "DP-2"))
          (layout (layout-on wm "DP-1")))
      (loop repeat 2
            do (unplug wm "DP-1")
               (is (equal layout (layout-on wm "DP-2")))
               (plug wm "DP-1")
               (is (equalp strip (cell-tree home)))
               (is (equalp blank (cell-tree host)))
               (unplug wm "DP-2")
               (is (equal layout (layout-on wm "DP-1")))
               (plug wm "DP-2")))))

(test a-blank-display-has-its-own-rule-back-also-after-a-restart
  (multiple-value-bind (wm strip blank) (strip-beside-a-blank-display)
    (let ((layout (layout-on wm "DP-1")))
      (unplug wm "DP-1")
      (let ((again (restored-as-saved (saved-of (state-snapshot wm)))))
        (plug again "DP-2")
        (is (equal layout (layout-on again "DP-2")))
        (plug again "DP-1")
        (is (equal layout (layout-on again "DP-1")))
        (is (equal (container-id strip)
                   (container-id (cell-tree (cell-of again (current-context again) "DP-1")))))
        (is (equalp blank (cell-tree (cell-of again (current-context again) "DP-2"))))))))

(test a-blank-display-has-its-own-rule-back-once-what-entered-it-is-gone
  (multiple-value-bind (wm strip blank) (strip-beside-a-blank-display)
    (let ((host (cell-of wm (current-context wm) "DP-2")))
      (unplug wm "DP-1")
      (cell-remove-windows host (tree-windows strip))
      (settle-displays wm)
      (is (equalp blank (cell-tree host))))))

;; Each display keeps what it has, whatever goes and returns, in any order. ONE has a layout
;; of its own or none, and the user works on OTHER.

(defun describe-display (wm connector)
  "Give the display on CONNECTOR of WM a description, which real displays have."
  (setf (monitor-description (monitor-on wm connector)) (format nil "display ~A" connector)))

(defun play-displays (wm events)
  "Do EVENTS to WM, each (:on CONNECTOR...) or (:off CONNECTOR...), the displays of one at
once. A display has the description DESCRIBE-DISPLAY gives it."
  (loop for (event . connectors) in events
        do (ecase event
             (:off (apply #'unplug wm connectors))
             (:on (dolist (connector connectors)
                    (announce wm connector :description (format nil "display ~A" connector)))
              (apply #'identify wm connectors)))))

(defun strip-on-the-second-display (one-has)
  "A WM whose current context has on DP-1 the windows of the names ONE-HAS, and on DP-2,
which has the focus, a strip."
  (let* ((mint (alphabet-minter))
         (windows (mapcar (lambda (name) (snapshot-window mint name)) '("a" "b" "c")))
         (own (mapcar (lambda (name) (snapshot-window mint name)) one-has)))
    (destructuring-bind (a b c) windows
      (let ((wm (apply #'register-windows
                       (two-monitor-wm :minter mint :tree `(tabbed () ,@own))
                       (append own windows))))
        (edit-tree (cell-of wm (current-context wm) "DP-2")
                   (constantly (tree-of `(run-h () ,a (,b 1 1/3) (tabbed () ,c)))))
        (describe-display wm "DP-1")
        (describe-display wm "DP-2")
        (focus-monitor (wm-seat wm) (monitor-on wm "DP-2") wm)
        (settle-displays wm)
        wm))))

(test each-display-has-its-own-layout-back-whatever-goes-and-returns-in-any-order
  (dolist (one-has '(() ("d")))
    (loop for events in
          '(;; docked with the lid shut, the cable out and then the lid open, and back
            ((:off "DP-1") (:off "DP-2") (:on "DP-1") (:on "DP-2") (:off "DP-1") (:on "DP-1"))
            ;; the lid open before the cable is out
            ((:off "DP-1") (:on "DP-1") (:off "DP-2") (:on "DP-2") (:off "DP-1") (:on "DP-1"))
            ;; two displays sleep and wake, one by one in each order, and at once
            ((:off "DP-1") (:off "DP-2") (:on "DP-1") (:on "DP-2"))
            ((:off "DP-1") (:off "DP-2") (:on "DP-2") (:on "DP-1"))
            ((:off "DP-2") (:off "DP-1") (:on "DP-1") (:on "DP-2"))
            ((:off "DP-2") (:off "DP-1") (:on "DP-2") (:on "DP-1"))
            ((:off "DP-1") (:off "DP-2") (:on "DP-1" "DP-2"))
            ((:off "DP-2") (:off "DP-1") (:on "DP-1" "DP-2"))
            ((:off "DP-1" "DP-2") (:on "DP-1") (:on "DP-2"))
            ((:off "DP-1" "DP-2") (:on "DP-2") (:on "DP-1"))
            ((:off "DP-1" "DP-2") (:on "DP-1" "DP-2")))
          do (let* ((wm (strip-on-the-second-display one-has))
                    (one (layout-on wm "DP-1"))
                    (two (layout-on wm "DP-2")))
               (play-displays wm events)
               (is (equal (list one two) (list (layout-on wm "DP-1") (layout-on wm "DP-2")))
                   "with ~S on DP-1, after ~S: ~S and ~S" one-has events
                   (layout-on wm "DP-1") (layout-on wm "DP-2"))))))

(test a-held-context-goes-to-the-hosts-cells-and-is-shown-again-on-return
  (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat near far))
    (let ((c (first (adopted-windows :c)))
          (web (find-context wm "web"))
          (away (monitor-on wm "DP-2")))
      (register-also wm c)
      (tile-last (cell-of wm web "DP-2") c)
      (hold wm web "DP-2")
      (unplug wm "DP-2")
      (is (eq web (monitor-held-context away)))
      (is (equal '((:c "DP-2")) (on-display wm "DP-1" web)))
      (is-on-displays wm '("DP-1" :a (:b "DP-2")))
      (plug wm "DP-2")
      (is (eq web (orrery.wm::monitor-context away wm)))
      (is (equal '(:c) (on-display wm "DP-2" web))))))

(test a-shown-pad-is-shown-again-and-the-float-of-one-that-does-not-travel-goes-home
  (destructuring-bind (p) (adopted-windows :p)
    (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
      (declare (ignore seat))
      (show-on wm pad "DP-2")
      (unplug wm "DP-2")
      (is (eq pad (current-pad-of wm "DP-2")))
      (is-true (pad-shown-flag-of wm "DP-2"))
      ;; the host's own cell of it, which has the float meanwhile
      (summon-pad pad nil wm nil (monitor-on wm "DP-1"))
      (is (equal '((:p "DP-2")) (on-display wm "DP-1" pad)))
      (plug wm "DP-2")
      (is (eq pad (shown-pad wm (monitor-on wm "DP-2"))))
      (is (equal '(:p) (on-display wm "DP-2" pad)))
      (is (equal '() (on-display wm "DP-1" pad))))))

(test a-pad-that-travels-stays-where-it-was-summoned-while-its-display-was-away
  ;; DP-1, the host, has the float already; DP-3 has to fetch it.
  (dolist (summoned '("DP-1" "DP-3"))
    (destructuring-bind (p) (adopted-windows :p)
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p :outputs *three-outputs*)
        (declare (ignore seat))
        (unplug wm "DP-2")
        (summon-pad pad nil wm nil (monitor-on wm summoned) t)
        (plug wm "DP-2")
        (is (equal summoned (pad-connector wm pad p)) "summoned on ~A" summoned)
        (is (equal '(:p) (on-display wm summoned pad)) "summoned on ~A" summoned)))))

(test a-window-sent-to-a-cell-where-it-is-a-guest-is-held-once-and-still-goes-home
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat far a))
    (let ((web (cell-of wm "web" "DP-1")))
      (tile-last web b)
      (unplug wm "DP-2")
      (let ((*wm* wm))
        (is (eq :detached (orrery.wm::move-window-to-cell wm nil b near web))))
      (is (equal '() (on-display wm "DP-1" (find-context wm "web"))))
      (is-on-displays wm '("DP-1" :a (:b "DP-2")))
      (plug wm "DP-2")
      (is-on-displays wm '("DP-1" :a) '("DP-2" :b)))))

(test an-embed-follows-the-windows-of-its-home-from-host-to-host-and-back
  ;; The embed is on DP-4, which stays; its home is web's cell on DP-1.
  (destructuring-bind (w1 w2) (adopted-windows :w1 :w2)
    (let* ((wm (register-windows
                (make-test-wm :outputs *three-outputs* :contexts '((:name "web")))
                w1 w2)))
      (tile-last (cell-of wm "web" "DP-1") w1 w2)
      (plug wm "DP-4")
      (let ((host (cell-of wm (current-context wm) "DP-4"))
            (leaf (embed-of wm "web" "DP-1")))
        (tile-last host leaf)
        (flet ((is-shown (connector &rest windows)
                 (is (equal (list windows) (embedded-windows wm host)) "on ~A" connector)
                 (is (equal (format nil "web · ~A" connector)
                            (orrery.wm::item-caption
                             wm (cdr (assoc leaf (cell-shown-embeds wm host))))))))
          (is-shown "DP-1" w1 w2)
          (unplug wm "DP-1")
          (is-shown "DP-2" w1 w2)
          (unplug wm "DP-2")
          (is-shown "DP-3" w1 w2)
          (edit-holding-tree host w1 (lambda (tree) (tree-swap tree w1 :next)) wm)
          (is (equal (list w2 w1) (tree-windows (cell-tree (cell-of wm "web" "DP-3")))))
          (is-shown "DP-3" w2 w1)
          (plug wm "DP-2")
          (is-shown "DP-2" w1 w2)
          (plug wm "DP-1")
          (is-shown "DP-1" w1 w2))))))

(test an-embed-comes-back-with-its-display-unless-the-user-removed-it-from-the-host
  (dolist (removed '(nil t))
    (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
      (declare (ignore seat))
      (tile-last far (embed-of wm "web" "DP-1"))
      (unplug wm "DP-2")
      (is-on-displays wm '("DP-1" :a (:b "DP-2") (:embed "DP-2")))
      (when removed
        (orrery.wm::detach-embed wm near (find-if #'embed-p (leaves-of near))))
      (plug wm "DP-2")
      (is-on-displays wm '("DP-1" :a) (if removed '("DP-2" :b) '("DP-2" :b :embed))))))

(test a-window-added-to-the-group-stays-on-the-host
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore seat a))
    (destructuring-bind (c d) (adopted-windows :c :d)
      (register-also wm c d)
      (tile-last far d)
      (unplug wm "DP-2")
      (edit-tree near (lambda (tree) (tree-insert tree c (list :after b))))
      (is (member c (tree-windows (group-in near))) "fixture: not in the group")
      (is-on-displays wm '("DP-1" :a (:b "DP-2") :c (:d "DP-2")))
      (plug wm "DP-2")
      (is-on-displays wm '("DP-1" :a :c) '("DP-2" :b :d)))))

(test a-match-made-is-not-undone-by-a-later-one
  ;; two displays of one description, each back on a new socket, the other's identified first
  (multiple-value-bind (wm) (two-display-wm)
    (let ((near (monitor-on wm "DP-1"))
          (far (monitor-on wm "DP-2")))
      (setf (monitor-description near) "a screen"
            (monitor-description far) "a screen")
      (unplug wm "DP-1" "DP-2")
      (plug wm "HDMI-2" :description "a screen")
      (is (eq near (monitor-on wm "HDMI-2")) "the one used last")
      (plug wm "HDMI-1" :description "a screen")
      (is (eq near (monitor-on wm "HDMI-2")))
      (is (eq far (monitor-on wm "HDMI-1")))
      (is-on-displays wm '("HDMI-2" :a) '("HDMI-1" :b)))))

(test a-window-removed-from-the-host-returns-to-neither-display
  ;; though a third, which holds it too, still has it
  (dolist (third '(nil t))
    (let* ((wm (apply #'wm-on-displays '("DP-1" :a :x) '("DP-2" :a)
                      (and third '(("DP-3" :a)))))
           (context (current-context wm))
           (elsewhere (add-context wm))
           (a (called wm :a)))
      (unplug wm "DP-1")
      (let ((*wm* wm))
        (is (eq :moved (orrery.wm::move-window-to-cell
                        wm nil a (cell-of wm elsewhere "DP-2")
                        (cell-of wm context "DP-2")))))
      (plug wm "DP-1")
      (is (equal (and third '("DP-3")) (holds-on wm context a))))))

(test the-focused-display-with-no-window-is-focused-again-unless-another-was-meanwhile
  (dolist (elsewhere '(nil t))
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a)))
        (use-other-display wm)
        (unplug wm "DP-2")
        (when elsewhere
          (use-monitor wm (monitor-on wm "DP-1")))
        (plug wm "DP-2")
        (is (equal (if elsewhere "DP-1" "DP-2")
                   (monitor-connector (focused-monitor wm))))))))

(test a-window-opened-with-every-display-gone-stays-on-the-one-that-went-last
  (loop for (first last) in '(("DP-1" "DP-2") ("DP-2" "DP-1"))
        do (dolist (returns '(("DP-1" "DP-2") ("DP-2" "DP-1")))
             (with-manage-config
               (multiple-value-bind (wm) (two-display-wm)
                 (unplug wm first)
                 (unplug wm last)
                 (let ((window (arriving-window wm "foot")))
                   (adopt-windows wm)
                   (dolist (connector returns)
                     (plug wm connector))
                   (is (equal (list last) (holds-on wm (current-context wm) window))
                       "~A went last, returns ~A" last returns)))))))

(test a-fullscreen-lost-with-its-display-starts-again-on-the-hosts-output
  ;; (record-lost-fullscreen) and what is fullscreen on a third display is sent nothing
  (with-zero-style
    (let* ((b (proxied-window :b-node))
           (c (proxied-window :c-node))
           (wm (register-windows (make-test-wm :outputs *three-outputs*) b c)))
      (loop for (window connector) in (list (list b "DP-2") (list c "DP-3"))
            do (tile-last (cell-of wm (current-context wm) connector) window)
               (setf (window-fullscreen-requested-p window) t))
      (arranged wm)
      (unplug wm "DP-2")
      (let ((calls (zoom-calls (arranged wm))))
        (is (equal `((:inform-not-fullscreen ,(window-proxy b))
                     ,@(fullscreen-start b (output-proxy (output-on wm "DP-1"))))
                   (calls-about b calls)))
        (is (null (calls-about c calls)))))))

(test of-two-embeds-whose-homes-an-unplug-made-one-the-first-shows-it
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm "DP-3" "DP-1")
    (declare (ignore embeds))
    (destructuring-bind (w1 w2 w3 w4) windows
      (declare (ignore w2))
      (unplug wm "DP-3")
      (is (equal (list (list w1 w4 w3) '()) (embedded-windows wm host)))
      (plug wm "DP-3")
      (is (equal (list (list w3) (list w1 w4)) (embedded-windows wm host))))))

;; No command embeds a context in itself, and a restart drops such an embed: the state is made
;; by hand, and the check of a settled WM, which saves it, is left out.
(test an-embed-an-unplug-leaves-showing-its-own-cell-shows-nothing
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm)
    (declare (ignore host embeds))
    (let ((own (cell-of wm "web" "DP-1"))
          (output (monitor-output (monitor-on wm "DP-3")))
          (*wm* wm))
      (tile-last own (embed-of wm "web" "DP-3"))
      (orrery.wm::forget-output wm output)
      (is-true (settle-monitors wm))
      (is (equal '(()) (embedded-windows wm own)))
      (alexandria:appendf (wm-outputs wm) (list output))
      (is-true (settle-monitors wm))
      (is (equal (list (list (third windows))) (embedded-windows wm own))))))

(test the-keyboard-on-a-window-of-an-embed-whose-home-is-away-is-there-after-a-restart
  ;; web's cell on DP-2 is the embed's home, and DP-1 has its windows while DP-2 is away
  (destructuring-bind (a p q) (adopted-windows :a :p :q)
    (let* ((wm (register-windows (make-test-wm :outputs *two-outputs* :tree `(share-h () ,a)
                                               :contexts '((:name "web")))
                                 a p q))
           (near (cell-of wm (current-context wm) "DP-1")))
      (give-identifiers a "a" p "p" q "q")
      ;; ids a file can hold
      (loop for window in (list a p q)
            for id in '("7777772" "7777773" "7777774")
            do (setf (slot-value window 'orrery.wm::id) id))
      (tile-last (cell-of wm "web" "DP-2") p q)
      (tile-last near (embed-of wm "web" "DP-2"))
      (focus-in-order (wm-seat wm) near (list a q) wm)
      (unplug wm "DP-2")
      (is (eq q (keyboard-focus (wm-seat wm) wm)) "fixture: the keyboard is not on q")
      (let ((again (restored-as-saved (saved-of (state-snapshot wm)))))
        (is (equal (identifier-named "q")
                   (window-identifier (keyboard-focus (wm-seat again) again))))))))

;;; The marks a window comes home with

(defun marks-wm ()
  "A WM a restart file can hold, whose current context has \"a\" on DP-1, and on DP-2, which
has the focus, \"b\" beside a container of \"c\" and \"d\", and \"f\" floating."
  (let* ((mint (alphabet-minter))
         (windows (mapcar (lambda (name) (snapshot-window mint name)) '("a" "b" "c" "d" "f"))))
    (destructuring-bind (a b c d f) windows
      (let* ((wm (apply #'register-windows
                        (two-monitor-wm :minter mint :tree `(share-h () ,a)) windows))
             (far (cell-of wm (current-context wm) "DP-2")))
        (edit-tree far (constantly (tree-of `(share-h () ,b (share-v () ,c ,d)))))
        (add-floats far (floats-in-box f))
        (focus-in-order (wm-seat wm) far (list c d f b) wm)
        wm))))

(defun once-home (act-before act-away &key restarted-p)
  "MARKS-WM once ACT-BEFORE was done, DP-2 went, ACT-AWAY was done and DP-2 came back and was
focused, each act a function of the WM; with RESTARTED-P orrery restarted while it was away."
  (let ((wm (marks-wm)))
    (funcall act-before wm)
    (unplug wm "DP-2")
    (funcall act-away wm)
    (when restarted-p
      (setf wm (restored-as-saved (saved-of (state-snapshot wm))))
      (plug wm "DP-1"))
    (plug wm "DP-2")
    (focus-monitor (wm-seat wm) (monitor-on wm "DP-2") wm)
    wm))

(defun window-identified (wm name)
  "The window of WM whose identifier is that of NAME, which a restart keeps."
  (find (identifier-named name) (wm-windows wm) :key #'window-identifier :test #'equal))

(defun shown-at-home (wm name)
  "How the window NAME shows in the current context on DP-2 of WM: :MINIMISED, or its zoom,
:NONE when it has none."
  (let ((cell (cell-of wm (current-context wm) "DP-2"))
        (window (window-identified wm name)))
    (if (member window (cell-suppressed-windows cell))
        :minimised
        (orrery.model:held-zoom (cell-tree cell) (cell-floating cell) window
                                #'orrery.wm::window-zoom-requested-p))))

(defun running (command &optional name)
  "An act: COMMAND, with the keyboard on the window NAME when one is given."
  (lambda (wm)
    (when name
      (user-focus (wm-seat wm) (window-identified wm name) wm))
    (run-command wm command)))

(defun client-asking (zoom on-p name)
  "An act: the client of the window NAME asks to enter (ON-P) or leave ZOOM."
  (lambda (wm) (orrery.wm::client-requests wm (window-identified wm name) zoom on-p)))

(defun in-turn (&rest acts)
  (lambda (wm) (dolist (act acts) (funcall act wm))))

(test a-window-comes-home-with-the-marks-the-user-or-its-client-gave-it-on-the-host
  (dolist (restarted-p '(nil t))
    (dolist (name '("b" "c" "f"))
      (loop for (what before away shown) in
            (list (list "minimised before, restored on the host"
                        (running #'minimise name) (running #'restore-last) :none)
                  (list "minimised on the host"
                        #'identity (running #'minimise name) :minimised)
                  (list "its client left the fullscreen the user gave it"
                        (running #'toggle-fullscreen name) (client-asking :fullscreen nil name)
                        :none)
                  (list "its client asked for the fullscreen the user had ended"
                        (in-turn (client-asking :fullscreen t name)
                                 (running #'toggle-fullscreen name))
                        (client-asking :fullscreen t name)
                        :fullscreen)
                  (list "maximised on the host"
                        #'identity (running #'toggle-maximized name) :maximized)
                  (list "nothing was done on the host"
                        (running #'toggle-fullscreen name) #'identity :fullscreen))
            do (let ((wm (once-home before away :restarted-p restarted-p)))
                 (is (eq shown (shown-at-home wm name))
                     "~A, ~A, restarted ~A: ~S" name what restarted-p
                     (shown-at-home wm name))
                 (dolist (other (remove name '("b" "c" "d" "f") :test #'equal))
                   (is (eq :none (shown-at-home wm other))
                       "~A with ~A, ~A" other name what)))))))

(test a-window-restored-on-the-host-takes-the-keyboard-at-home
  (dolist (restarted-p '(nil t))
    (dolist (name '("b" "c" "f"))
      (let ((wm (once-home (running #'minimise name) (running #'restore-last)
                           :restarted-p restarted-p)))
        (is (eq (window-identified wm name) (keyboard-focus (wm-seat wm) wm))
            "~A, restarted ~A" name restarted-p)))))

(defun shading (mark item-of)
  "An act: the minimised mark of the item ITEM-OF answers, for the cell of the current context
on the focused display, set to MARK."
  (lambda (wm)
    (let* ((*wm* wm)
           (cell (presented-cell wm))
           (item (funcall item-of wm cell)))
      (if mark
          (minimise-item wm cell item)
          (restore-item cell item wm)))))

(defun container-round (name)
  "For SHADING: the container that holds the window NAME."
  (lambda (wm cell) (second (lineage (cell-tree cell) (window-identified wm name)))))

(test a-minimised-group-comes-home-as-minimised-windows-and-a-container-open-when-one-was
  (dolist (restarted-p '(nil t))
    (flet ((is-home (expected before away)
             (let ((wm (once-home before away :restarted-p restarted-p)))
               (is (equal expected (mapcar (lambda (name) (shown-at-home wm name))
                                           '("b" "c" "d" "f"))))
               wm)))
      (let ((shut (shading :on (container-round "c")))
            (one-back (shading nil (lambda (wm cell)
                                     (declare (ignore cell))
                                     (window-identified wm "d")))))
        ;; the whole group: its tiles alone, and no container of the display is marked
        (let ((wm (is-home '(:minimised :minimised :minimised :none)
                           #'identity (shading :on (container-round "b")))))
          (funcall one-back wm)
          (is (equal '(:minimised :minimised :none)
                     (mapcar (lambda (name) (shown-at-home wm name)) '("b" "c" "d")))))
        (is-home '(:none :none :none :none) shut one-back)
        ;; untouched, it is one act that opens both again
        (let ((wm (is-home '(:none :minimised :minimised :none) shut #'identity)))
          (funcall one-back wm)
          (is (equal '(:none :none)
                     (mapcar (lambda (name) (shown-at-home wm name)) '("c" "d")))))))))

(test a-window-fullscreen-on-the-host-that-stays-there-is-not-fullscreen-at-home
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (declare (ignore seat))
    (tile-last far a)
    (unplug wm "DP-2")
    (mark-in-cell near a :fullscreen :on)
    (plug wm "DP-2")
    (is (equal '(:on) (remove nil (marks-in-cells wm a :fullscreen))))
    (is (null (occurrence-marks (cell-tree far) '() a)))))

;; Found by the property tests of displays; one display is enough for it.
(test a-container-whose-tile-is-all-gap-floats-in-a-box-the-file-can-hold
  (let ((*style* (test-style :inner-gap 20)))
    (destructuring-bind (a b c) (adopted-windows :a :b :c)
      (let* ((wm (register-windows
                  (make-test-wm :outputs (subseq *two-outputs* 0 1)
                                :tree `(share-h () (,a 9) (share-v () ,b ,c)))
                  a b c))
             (cell (cell-of wm))
             (narrow (child-item (second (container-children (cell-tree cell)))))
             (*wm* wm))
        (is-true (toggle-floating-in-cell wm (wm-seat wm) (list narrow) cell))
        (is (equal '(:b :c) (mapcar #'window-proxy (floating-windows (cell-floating cell)))))
        (settle-displays wm)))))

;;; The manage sequence settles the displays (MANAGE, RELEASE-RESTORE)

(defmacro with-managed-displays (&body body)
  "Run BODY with what a manage sequence reads bound to the tests' own values: the rules,
the zero style and an empty root keymap (STD-001)."
  `(with-manage-rules
     (with-zero-style
       (with-test-root ((test-keymap))
         ,@body))))

(defun overlay-keyboard-wm (role connectors &key base-p)
  "A WM on the displays CONNECTORS, whose seat has the keyboard on p, a float on the last of
them of the pins or, when ROLE is :PAD, of the pad shown there. With BASE-P the current
context tiles a, which the seat never used, on the first. Nothing else is in a cell."
  (destructuring-bind (a p) (loop for name in '(:a :p)
                                  collect (adopted-window name name 50 50))
    (let* ((wm (make-test-wm :outputs (subseq *three-outputs* 0 (length connectors))))
           (seat (wm-seat wm))
           (overlay (if (eq role :pad) (ensure-pad "app" wm) (pinned-context wm)))
           (cell (cell-of wm overlay (first (last connectors)))))
      (register-windows wm a p)
      (when base-p
        (tile-last (cell-of wm) a))
      (add-floats cell (floats-in-box p))
      (when (eq role :pad)
        (show-on wm overlay (first (last connectors))))
      (focus-in-order seat cell (list p) wm)
      wm)))

(defun keyboard-once-managed (wm)
  "Where the keyboard of WM's seat is after a manage sequence (KEYBOARD-PLACE-ON)."
  (manage-sent wm)
  (keyboard-place-on wm))

(test the-keyboard-is-on-a-window-in-sight-after-an-unplug-and-after-the-return
  ;; (ROLE BASE-P AWAY): where the keyboard is while DP-2, which has p, is away. An unplug
  ;; hides a pad, so with no tile on the host nothing is in sight then.
  (with-managed-displays
    (loop for (role base-p away) in '((:pinned nil (:p "DP-1")) (:pinned t (:a "DP-1"))
                                      (:pad nil (nil "DP-1")) (:pad t (:a "DP-1")))
          do (let* ((wm (overlay-keyboard-wm role '("DP-1" "DP-2") :base-p base-p))
                    (order (copy-list (wm-monitors wm))))
               (is (equal '(:p "DP-2") (keyboard-once-managed wm)) "fixture: ~A" role)
               (unplug wm "DP-2")
               (is (equal away (keyboard-once-managed wm)) "~A, tile ~A: away" role base-p)
               (plug wm "DP-2")
               (is (equal '(:p "DP-2") (keyboard-once-managed wm))
                   "~A, tile ~A: back" role base-p)
               (is (equal order (wm-monitors wm)) "the order of use was written")))))

(test the-keyboard-is-on-a-pin-in-sight-after-an-unplug-that-ends-a-switch
  (with-managed-displays
    (let* ((wm (overlay-keyboard-wm :pinned '("DP-1" "DP-2")))
           (cell (cell-of wm (pinned-context wm) "DP-2"))
           (a (called wm :a)))
      (add-floats cell (floats-in-box a))
      (focus-in-order (wm-seat wm) cell (list a) wm)
      (start-previewing wm (wm-seat wm) :switch :p)
      (unplug wm "DP-2")
      (is (null (seat-gesture (wm-seat wm))) "fixture: the switch goes on")
      (is (equal '(:a "DP-1") (keyboard-once-managed wm))))))

(test only-a-display-that-comes-or-goes-takes-the-keyboard-from-an-empty-layout-to-a-pin
  (with-managed-displays
    (let ((wm (overlay-keyboard-wm :pinned '("DP-1"))))
      (setf (seat-stored-cell (wm-seat wm) wm) (cell-of wm))
      (is (equal '(nil "DP-1") (keyboard-once-managed wm)))
      (unplug wm "DP-1")
      (plug wm "DP-1")
      (is (equal '(:p "DP-1") (keyboard-once-managed wm))))))

(test the-keyboard-is-on-a-pin-in-sight-after-a-restart-with-an-empty-layout
  (let* ((mint (alphabet-minter))
         (p (snapshot-window mint "p"))
         (wm (register-windows (make-test-wm :minter mint) p))
         (cell (cell-of wm (pinned-context wm))))
    (add-floats cell (floats-in-box p))
    (focus-in-order (wm-seat wm) cell (list p) wm)
    (let ((again (restored-as-saved (saved-of (state-snapshot wm)))))
      (plug again "DP-1")
      (is (eq (window-identified again "p") (keyboard-focus (wm-seat again) again))))))

(test nothing-is-laid-out-until-its-display-is-identified
  (with-managed-displays
    (let* ((a (adopted-window :a :a-node))
           (wm (register-windows (make-test-wm :tree `(share-h () ,a)) a)))
      (announce wm "DP-1" :rect '(0 0 800 600))
      (let ((sent (manage-sent wm)))
        (is (quiet-p sent) "~S" sent)
        (is (null (sizes-told sent))))
      (is (null (plan-windows (on-screen-plan wm))))
      (identify-outputs wm '("DP-1"))
      (is (equal '((:a 800 600)) (sizes-told (manage-sent wm)))))))

(test each-identified-display-is-laid-out-in-what-its-panels-leave
  (with-managed-displays
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let ((wm (register-windows (make-test-wm :tree `(share-h () ,a)) a b)))
        (set-up-monitor wm "DP-1" :monitor (focused-monitor wm))
        (set-up-monitor wm "DP-2")
        (tile-last (cell-of wm (current-context wm) "DP-2") b)
        (setf (output-non-exclusive-area (announce wm "DP-1" :rect '(0 0 800 600)))
              (rect 0 20 800 580)
              (output-non-exclusive-area (announce wm "DP-2" :rect '(800 0 1000 700)))
              (rect 800 0 1000 670))
        (identify-outputs wm '("DP-1" "DP-2"))
        (let ((told (sizes-told (manage-sent wm))))
          (is (alexandria:set-equal '((:a 800 580) (:b 1000 670)) told :test #'equal)
              "told ~S" told))))))

(test a-message-behind-a-displays-arrival-sees-it-matched
  ;; (LABEL HELD-P): with a hold, the display is identified by a message, so only
  ;; RELEASE-RESTORE can have matched it for the reader.
  (loop for (label held-p) in '(("by the manage sequence" nil) ("by release-restore" t))
        do (with-managed-displays
             (let ((wm (make-test-wm :held-p held-p))
                   (seen nil))
               (announce wm "DP-1")
               (flet ((identify-it () (identify-outputs wm '("DP-1")))
                      (read-output () (setf seen (monitor-output (focused-monitor wm)))))
                 (if held-p
                     (manage-after-posting wm #'identify-it
                                           (lambda () (release-restore wm))
                                           #'read-output)
                     (progn (identify-it)
                            (manage-after-posting wm #'read-output))))
               (is (eq (output-of-display wm "DP-1") seen) "~A: saw ~S" label seen)))))

(test the-windows-of-a-removed-display-have-moved-before-the-mailbox-is-drained
  (with-managed-displays
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore seat far a))
      (orrery.wm::forget-output wm (monitor-output (monitor-on wm "DP-2")))
      (let ((seen nil))
        (manage-after-posting wm (lambda () (setf seen (cell-holds-window-p near b))))
        (is-true seen)))))

;;; A settling that fails is tried once more, in a sequence orrery asks for

(defun returning-display-wm (&rest arguments)
  "A TWO-DISPLAY-WM built from ARGUMENTS whose DP-2 went, so that DP-1 has :B, and is back:
identified, and matched by the next settling."
  (let ((wm (apply #'two-display-wm arguments)))
    (unplug wm "DP-2")
    (announce wm "DP-2")
    (identify-outputs wm '("DP-2"))
    wm))

(defun is-before-the-return (wm)
  "Check that RETURNING-DISPLAY-WM's WM is as its DP-2 left it."
  (is (null (monitor-output (monitor-on wm "DP-2"))))
  (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-2")))

(defun asked-for (sent)
  "How many manage sequences SENT, the requests of one, ask for."
  (length (calls-named :manage-dirty sent)))

(defparameter *settling-failure* '("settling the displays" injected-fault)
  "The report of a settling a fault stopped, as CONTAINED-IN gives it.")

(test a-settling-that-always-fails-asks-for-one-retry-each-time-something-starts-a-sequence
  (with-managed-displays
    (let ((wm (returning-display-wm)))
      (with-fault ('orrery.wm::drop-settled-debts :at :before :repeat t)
        (dotimes (start 3)
          (let ((sequences (manage-while-asked wm)))
            (is (equal '(1 0) (mapcar #'asked-for sequences)))
            (is (equal (list (list *settling-failure*) (list *settling-failure*))
                       (mapcar #'contained-in sequences))))
          (is-before-the-return wm))))))

(test a-settling-that-fails-once-is-done-in-the-sequence-orrery-asks-for
  (with-managed-displays
    (let ((wm (returning-display-wm)))
      (flet ((fail-once ()
               (let ((sequences '()))
                 (with-fault ('orrery.wm::drop-settled-debts :at :before)
                   (setf sequences (manage-while-asked wm)))
                 (is (equal '(1 0) (mapcar #'asked-for sequences)))
                 (is-true (quiet-p (second sequences)))
                 (second sequences))))
        (is (member '(:b 200 100) (sizes-told (fail-once)) :test #'equal))
        (is-on-displays wm '("DP-1" :a) '("DP-2" :b))
        ;; and it is as ready for the next fault
        (fail-once)))))

(test two-settlings-that-fail-in-one-sequence-ask-for-one-retry
  ;; RELEASE-RESTORE settles too, in the sequence something starts or in the retry
  (flet ((asked (wm &rest releases)
           (loop for release-p in releases
                 for sent = (if release-p
                                (manage-after-posting wm (lambda () (release-restore wm)))
                                (manage-sent wm))
                 do (is (equal (make-list (if release-p 2 1)
                                          :initial-element *settling-failure*)
                               (contained-in sent)))
                 collect (asked-for sent))))
    (loop for releases in '((t nil nil) (nil t nil))
          do (with-managed-displays
               (let ((wm (returning-display-wm :held-p t)))
                 (with-fault ('orrery.wm::drop-settled-debts :at :before :repeat t)
                   (is (equal '(1 0 1) (apply #'asked wm releases)) "~S" releases))
                 (is-before-the-return wm))))))

(test the-messages-of-a-sequence-whose-settling-fails-see-the-displays-as-they-were
  (with-managed-displays
    (let ((wm (returning-display-wm))
          (read-p nil)
          (sent '()))
      (with-fault ('orrery.wm::drop-settled-debts :at :before)
        (setf sent (manage-after-posting wm (lambda ()
                                              (is-before-the-return wm)
                                              (setf read-p t)))))
      (is-true read-p)
      (is (equal '((:a 50 100) (:b 50 100)) (sizes-told sent))
          "the display that failed to settle is laid out: ~S" (sizes-told sent)))))

(test a-retry-river-cannot-be-asked-for-is-reported-and-asked-for-again-by-the-next
  (with-managed-displays
    (let ((wm (returning-display-wm)))
      (with-fault ('orrery.wm::drop-settled-debts :at :before :repeat t)
        (let ((sent (manage-sent wm :signals '(:manage-dirty))))
          (is (= 1 (asked-for sent)))
          (is (= 2 (length (contained-in sent))))
          (is (null (calls-named :error sent))))
        (is (equal '(1 0) (mapcar #'asked-for (manage-while-asked wm))))))))

(test a-stop-asks-for-its-own-sequence-and-for-no-retry
  (with-managed-displays
    (let ((wm (returning-display-wm)))
      (with-fault ('orrery.wm::drop-settled-debts :at :before :repeat t)
        (let ((sequences (manage-while-asked wm (lambda () (orrery.wm::end-session wm)))))
          (is (equal '(1 0) (mapcar #'asked-for sequences)))
          (is (equal '(:stop) (kinds (second sequences)))))))))

(test a-wm-whose-rollback-failed-asks-for-no-retry
  ;; the settling fails and is put back; then a message fails and cannot be
  (let ((wm (returning-display-wm)))
    (flet ((one-sequence ()
             (let ((*wm* wm))
               (with-managed-displays (manage wm))
               :ended)))
      (post (wm-mailbox wm)
            (lambda () (orrery.wm::call-unit "a message" (lambda () (error "no")))))
      (let ((outcome nil)
            (sent '()))
        (call-recording-global-reports
         (lambda ()
           (with-fault ('orrery.wm::drop-settled-debts :at :before)
             (with-fault ('restore-image :call 2 :at :before)
               (setf sent (recorded-send
                           wm (lambda ()
                                (setf outcome (sb-thread:join-thread
                                               (sb-thread:make-thread #'one-sequence)
                                               :timeout 10 :default :aborted)))))))))
        (is (eq :aborted outcome) "fixture: the rollback did not fail")
        (is (null (member :manage-dirty sent)))))))

(test a-retry-is-asked-for-before-the-request-that-ends-the-session
  ;; nothing orrery sends may follow that one
  (with-managed-displays
    (let ((wm (returning-display-wm))
          (sent '()))
      (setf (orrery.wm::wm-exit-requested wm) t)
      (with-fault ('orrery.wm::drop-settled-debts :at :before)
        (setf sent (requests-sent (append *exit-session-requests* *manage-requests*)
                                  (lambda () (let ((*wm* wm) (*cursor-theme* nil)) (manage wm))))))
      (is (= 1 (asked-for sent)))
      (is (equal '(:exit-session) (last (kinds sent)))))))

;;; A restart, a host chain and a match that fails, together

(defun host-chain-file ()
  "The restart file of a WM on DP-3, where two displays went after it: DP-1, which has a and
s, to DP-2, and that, which has b, to DP-3, which has c and s. Each is of its own size."
  (let* ((mint (alphabet-minter))
         (windows (loop for name in '("a" "b" "c" "s") collect (snapshot-window mint name)))
         (wm (apply #'register-windows
                    (make-test-wm :minter mint :outputs '(("DP-1" (0 0 800 600))
                                                          ("DP-2" (800 0 1000 700))
                                                          ("DP-3" (1800 0 1200 900))))
                    windows)))
    (destructuring-bind (a b c s) windows
      (loop for (connector . held) in `(("DP-1" ,a ,s) ("DP-2" ,b) ("DP-3" ,c ,s))
            for cell = (cell-of wm (current-context wm) connector)
            do (edit-tree cell (constantly (tree-of '(share-h ()))))
               (apply #'tile-last cell held)))
    (unplug wm "DP-1")
    (unplug wm "DP-2")
    (is (equal '("DP-2" "DP-3" nil)
               (loop for connector in '("DP-1" "DP-2" "DP-3")
                     for host = (monitor-host (monitor-on wm connector))
                     collect (and host (monitor-connector host))))
        "fixture: no host chain")
    (saved-of (state-snapshot wm))))

(defun host-chain-restarted (&rest restoring-keys)
  "A WM that is to restore HOST-CHAIN-FILE (RESTORING-WM, given RESTORING-KEYS), its windows
:A, :B, :C and :S. River has announced its three displays, each of the size it had."
  (let* ((saved (host-chain-file))
         (wm (apply #'restoring-wm saved
                    (mapcar #'window-facts-identifier (saved-state-windows saved))
                    :identify #'identity
                    :minter (restored-minter saved :generate (alphabet-minter))
                    restoring-keys)))
    (loop for (proxy name) in '((:a "a") (:b "b") (:c "c") (:s "s"))
          do (setf (window-proxy (window-identified wm name)) proxy))
    (loop for (connector . rect) in '(("DP-3" 1800 0 1200 900) ("DP-1" 0 0 800 600)
                                      ("DP-2" 800 0 1000 700))
          do (announce wm connector :rect rect))
    wm))

(defun is-told (sent expected label)
  "Check that SENT tells the sizes EXPECTED, as SIZES-TOLD gives them, in any order."
  (let ((told (sizes-told sent)))
    (is (and (= (length expected) (length told))
             (alexandria:set-equal expected told :test #'equal))
        "~A: told ~S, not ~S" label told expected)))

;; A size is right when it is the window's place in the layout of a display that holds it then:
;; while it is on its host, its place there, and never yet its place at home. The sizes of the
;; three displays make no place on one the size of a place on another.
(test a-host-chain-whose-last-match-is-interrupted-after-a-restart-is-home-in-orrerys-own-retry
  ;; (FIRST LAST HELD TOLD): the order the two are identified in, DP-3 having been first of
  ;; all; then who holds each window while LAST is not matched, and the sizes told.
  (loop with on-dp-3 = '(("DP-1") ("DP-2")
                         ("DP-3" :c (:s "DP-3" "DP-1") (:b "DP-2") (:a "DP-1")))
        with told-on-dp-3 = '((:c 400 900) (:s 400 900) (:b 200 900) (:a 200 900))
        for (first last held told)
          in '(("DP-1" "DP-2"
                (("DP-1" :a :s) ("DP-2") ("DP-3" :c :s (:b "DP-2")))
                ((:c 400 900) (:b 400 900) (:a 400 600) (:s 400 600)))
               ("DP-2" "DP-1"
                (("DP-1") ("DP-2" :b (:a "DP-1") (:s "DP-1")) ("DP-3" :c :s))
                ((:c 600 900) (:b 500 700) (:a 250 700) (:s 250 700))))
        do (dolist (released-p '(nil t))
             (with-managed-displays
               (let* ((wm (host-chain-restarted :held-p released-p))
                      (label (format nil "~A last, by ~:[manage~;release-restore~]"
                                     last released-p))
                      (read-p nil)
                      (failed '()))
                 (flet ((is-held (places)
                          (apply #'is-on-displays wm places))
                        (sent-once-identified (connector)
                          (identify-outputs wm (list connector))
                          (manage-sent wm)))
                   ;; before the failure; a WM that waits for its release has no window yet
                   (is-told (sent-once-identified "DP-3")
                            (if released-p '() told-on-dp-3) label)
                   (unless released-p
                     (is-held on-dp-3))
                   (is-told (sent-once-identified first) (if released-p '() told) label)
                   ;; the failure, once every window that goes home has gone
                   (identify-outputs wm (list last))
                   (is-fault-sound
                    (with-fault ('orrery.wm::drop-settled-debts
                                 :at :before
                                 :call (if released-p 2 1) ; the first is MANAGE's own
                                 :witness (lambda ()
                                            (loop for window in (wm-windows wm)
                                                  collect (holds-on wm (current-context wm)
                                                                    window))))
                      (setf failed
                            (if released-p
                                (manage-after-posting
                                 wm
                                 (lambda () (release-restore wm))
                                 (lambda ()
                                   (is-held on-dp-3)
                                   (setf read-p t)))
                                (manage-sent wm)))))
                   (is (eq released-p read-p) "~A: the read did not run" label)
                   (is (equal (list *settling-failure*) (contained-in failed)) "~A" label)
                   ;; restored, no display of the released WM is matched: nothing is laid out
                   (is-told failed (if released-p '() told) label)
                   (is-held (if released-p on-dp-3 held))
                   ;; the retry, which river runs only when it was asked to
                   (is (= 1 (asked-for failed)) "~A: no retry was asked for" label)
                   (when (plusp (asked-for failed))
                     (let ((sent (manage-sent wm)))
                       (is-told sent '((:c 600 900) (:b 1000 700) (:a 400 600) (:s 400 600))
                                label)
                       (is (zerop (asked-for sent)))))
                   (is-held '(("DP-1" :a :s) ("DP-2" :b) ("DP-3" :c :s)))
                   (settle-displays wm)))))))

;;; Until every output is identified, and after a restart

(defun two-display-file (&key away focused)
  "The restart file of a WM on DP-1, 800 by 600, which tiles a, and DP-2, 1000 by 700, which
tiles b and m, m minimised, and has h in the context \"web\", which is not shown. With FOCUSED,
a connector, that display was used last; DP-1 by default. With AWAY, a connector, that display
went before the file was written."
  (let* ((mint (alphabet-minter))
         (windows (loop for name in '("a" "b" "m" "h") collect (snapshot-window mint name)))
         (wm (apply #'register-windows
                    (make-test-wm :minter mint :tree '(share-h ())
                                  :outputs '(("DP-1" (0 0 800 600)) ("DP-2" (800 0 1000 700)))
                                  :contexts '((:name "web")))
                    windows)))
    (destructuring-bind (a b m h) windows
      (tile-last (cell-of wm (current-context wm) "DP-1") a)
      (let ((far (cell-of wm (current-context wm) "DP-2")))
        (edit-tree far (constantly (tree-of '(share-h ()))))
        (tile-last far b m)
        (mark-in-cell far m :minimised :on))
      (tile-last (cell-of wm "web" "DP-2") h))
    (when (equal focused "DP-2")
      (use-other-display wm))
    (when away
      (unplug wm away))
    (saved-of (state-snapshot wm))))

(defparameter *display-rects*
  '(("DP-1" (0 0 800 600)) ("DP-2" (800 0 1000 700)) ("DP-3" (1800 0 1200 900)))
  "The rect of each display a restart file of these tests names, or a new one has.")

(defun announce-displays-of (wm connectors)
  "ANNOUNCE to WM the displays on CONNECTORS, each of its rect (*DISPLAY-RECTS*)."
  (dolist (connector connectors)
    (announce wm connector
              :rect (second (assoc connector *display-rects* :test #'equal)))))

(defun restarted-displays (saved announced &key held-p new)
  "A WM that is to restore SAVED, held when HELD-P, each of its windows proxied by its name as
a keyword, with the windows NEW, names, which opened while no orrery ran and so are not in the
file, and the displays ANNOUNCED, connectors, announced and not identified."
  (let* ((wm (restoring-wm saved (append (mapcar #'window-facts-identifier
                                                 (saved-state-windows saved))
                                         (mapcar #'identifier-named new))
                           :identify #'identity :held-p held-p
                           :minter (restored-minter saved :generate (alphabet-minter))))
         (prefix (length (identifier-named ""))))
    (dolist (window (wm-windows wm))
      (setf (window-proxy window)
            (intern (string-upcase (subseq (window-identifier window) prefix)) :keyword)))
    (announce-displays-of wm announced)
    wm))

(defun restoring-sequence (wm released-p)
  "The requests of the manage sequence that applies WM's restore, by MANAGE's own step, or
with RELEASED-P by RELEASE-RESTORE."
  (if released-p
      (manage-after-posting wm (lambda () (release-restore wm)))
      (manage-sent wm)))

(defun reaching (wm sent &rest names)
  "The requests of SENT that reach a window of WM proxied by one of NAMES, less those that
greet it, which it gets on entering WM."
  (let ((ours (loop for window in (wm-windows wm)
                    when (member (window-proxy window) names)
                      collect (window-proxy window)
                      and when (orrery.wm::window-node window) collect it)))
    (remove-if (lambda (request)
                 (or (member (first request) '(:set-tiled :use-ssd :set-capabilities))
                     (not (intersection ours (rest request)))))
               sent)))

(defun is-left-alone (wm names label)
  "Check that a manage sequence of WM and the render that follows it reach none of the windows
NAMES, but to hide them: a display not yet identified is not drawn."
  (let ((reached (remove :hide (apply #'reaching wm (append (manage-sent wm) (rendered wm))
                                      names)
                         :key #'first)))
    (is (null reached) "~A: reached ~S" label reached)))

(defun windows-on (wm connector)
  "The proxies of the windows any context of WM holds on the display on CONNECTOR, sorted."
  (sort (loop for window in (wm-windows wm)
              when (some (lambda (context) (member connector (holds-on wm context window)
                                                   :test #'equal))
                         (orrery.wm::all-contexts wm))
                collect (window-proxy window))
        #'string<))

(test nothing-reaches-a-window-of-a-display-not-yet-identified-after-a-restart
  ;; DP-2 was used last, so a window that opened while no orrery ran is on it until DP-1 is
  ;; identified. (THEN ON-DP-1 ON-DP-2): what then happens to DP-2, and who is where.
  (loop for (then on-dp-1 on-dp-2)
          in '((:identified (:a) (:b :h :m :n))
               (:removed (:a :b :h :m :n) ()))
        do (dolist (released-p '(nil t))
             (with-managed-displays
               (let ((wm (restarted-displays (two-display-file :focused "DP-2")
                                             '("DP-1" "DP-2") :held-p released-p :new '("n")))
                     (theirs '(:b :m :h :n))
                     (label (format nil "~(~A~), released ~A" then released-p)))
                 ;; neither is identified, then DP-1 alone. The restore gives the keyboard
                 ;; back before any is, so that sequence is held to sizes alone.
                 (let ((sent (apply #'reaching wm (restoring-sequence wm released-p) theirs)))
                   (is (null (calls-named :propose-dimensions sent)) "~A: ~S" label sent))
                 (identify-outputs wm '("DP-1"))
                 (is-left-alone wm theirs label)
                 (is (equal '(:a) (windows-on wm "DP-1")) "~A: moved" label)
                 (if (eq then :identified)
                     (identify-outputs wm '("DP-2"))
                     (remove-outputs wm '("DP-2")))
                 (is-true (reaching wm (manage-sent wm) :b :n) "~A" label)
                 (is (equal on-dp-1 (windows-on wm "DP-1")) "~A: DP-1" label)
                 (is (equal on-dp-2 (if (eq then :identified) (windows-on wm "DP-2") ()))
                     "~A: DP-2" label)
                 (settle-displays wm))))))

(test a-window-new-on-an-identified-display-is-told-while-another-is-not-identified
  (with-managed-displays
    (dolist (minimised-p '(nil t))
      (let ((wm (restarted-displays (two-display-file) '("DP-1" "DP-2"))))
        (manage-sent wm)
        (identify-outputs wm '("DP-1"))
        (manage-sent wm)
        (let ((window (identified-window "new" :adopted-p nil)))
          (register-also wm window)
          (setf (window-proxy window) :n
                (orrery.wm::window-minimize-requested-p window) minimised-p)
          (let ((sent (manage-sent wm)))
            (is (equal (if minimised-p '(:n) '()) (first-proposals sent))
                "minimised ~A: ~S" minimised-p sent)
            (is (eq (not minimised-p) (and (assoc :n (sizes-told sent)) t))
                "minimised ~A: ~S" minimised-p sent)))))))

(test with-no-display-a-window-never-sent-a-size-is-told-0x0
  (with-managed-displays
    (let ((wm (restarted-displays (two-display-file) '("DP-1" "DP-2"))))
      (manage-sent wm)
      (identify-outputs wm '("DP-1" "DP-2"))
      (manage-sent wm)
      (remove-outputs wm '("DP-1" "DP-2"))
      (let ((window (identified-window "new" :adopted-p nil)))
        (register-also wm window)
        (setf (window-proxy window) :n)
        (is (equal '(:n) (first-proposals (manage-sent wm))))))))

(test an-output-announced-or-removed-before-it-is-identified-changes-nothing
  (with-managed-displays
    ;; DP-2 went, so DP-1 has its windows; (CONNECTOR) is it again, or one never met
    (dolist (connector '("DP-2" "DP-3"))
      (let ((wm (restarted-displays (two-display-file) '("DP-1" "DP-2"))))
        (manage-sent wm)
        (identify-outputs wm '("DP-1" "DP-2"))
        (manage-sent wm)
        (remove-outputs wm '("DP-2"))
        (let ((told (sizes-told (manage-sent wm)))
              (held (windows-on wm "DP-1")))
          (announce-displays-of wm (list connector))
          (dolist (step (list (constantly nil)
                              (lambda () (remove-outputs wm (list connector)))))
            (funcall step)
            (let ((sent (manage-sent wm)))
              (is (null (first-proposals sent)) "~A: ~S" connector sent)
              (is (equal told (sizes-told sent)) "~A: ~S" connector sent)
              (is (equal held (windows-on wm "DP-1")) "~A: moved" connector))))))))

(test two-displays-announced-together-and-identified-one-at-a-time-each-wait-their-turn
  (with-managed-displays
    (dolist (released-p '(nil t))
      (loop for (first last theirs) in '(("DP-1" "DP-2" (:b :m :h)) ("DP-2" "DP-1" (:a)))
            do (let ((wm (restarted-displays (two-display-file) '("DP-1" "DP-2")
                                             :held-p released-p))
                     (label (format nil "~A first, released ~A" first released-p)))
                 (restoring-sequence wm released-p)
                 (identify-outputs wm (list first))
                 (is-left-alone wm theirs label)
                 (identify-outputs wm (list last))
                 (manage-sent wm)
                 (is (equal '(:a) (windows-on wm "DP-1")) "~A" label)
                 (is (equal '(:b :h :m) (windows-on wm "DP-2")) "~A" label)
                 (settle-displays wm))))))

;; Each row of what may have happened while no orrery ran. (ROW AWAY ANNOUNCED ON): the
;; display the file was written without, the displays there now, and who is on each.
(test what-happened-to-the-displays-while-no-orrery-ran-is-settled
  (loop for (row away announced on)
          in '(("nothing changed" nil ("DP-1" "DP-2")
                (("DP-1" :a) ("DP-2" :b :h :m)))
               ("a display was unplugged" nil ("DP-1")
                (("DP-1" :a :b :h :m)))
               ("an unplugged one came back" "DP-2" ("DP-1" "DP-2")
                (("DP-1" :a) ("DP-2" :b :h :m)))
               ("a new display was plugged in" nil ("DP-1" "DP-2" "DP-3")
                (("DP-1" :a) ("DP-2" :b :h :m) ("DP-3")))
               ("all are off" nil ()
                ()))
        do (dolist (released-p '(nil t))
             (with-managed-displays
               (let ((wm (restarted-displays (two-display-file :away away) announced
                                             :held-p released-p))
                     (label (format nil "~A, released ~A" row released-p)))
                 (restoring-sequence wm released-p)
                 (identify-outputs wm announced)
                 (let ((sent (manage-sent wm)))
                   (is (quiet-p sent) "~A: ~S" label sent)
                   (is (eq (not (null announced))
                           (and (assoc :a (sizes-told sent)) t))
                       "~A: ~S" label sent))
                 (if announced
                     (loop for (connector . held) in on
                           do (is (equal held (windows-on wm connector)) "~A: ~A" label connector))
                     ;; the file's monitors wait, and are matched when their displays come
                     (progn
                       (announce-displays-of wm '("DP-1" "DP-2"))
                       (identify-outputs wm '("DP-1" "DP-2"))
                       (manage-sent wm)
                       (is (equal '(:a) (windows-on wm "DP-1")) "~A" label)
                       (is (equal '(:b :h :m) (windows-on wm "DP-2")) "~A" label)))
                 (settle-displays wm))))))

(test a-format-14-file-comes-through-a-display-identified-late-a-save-and-a-second-read
  (with-managed-displays
    (dolist (pad-floats-p '(nil t))
      (dolist (released-p '(nil t))
        (labels ((read-through (text)
                   (multiple-value-bind (saved problem) (decode-restart-text text)
                     (assert saved () "~A" problem)
                     (multiple-value-bind (wm windows)
                         (restoring-wm saved '("a" "f" "b" "p") :identify #'identity
                                       :held-p released-p
                                       :minter (restored-minter saved
                                                                :generate (alphabet-minter)))
                       (let ((output (announce wm "DP-1" :rect '(0 0 800 600))))
                         (restoring-sequence wm released-p)
                         (identify-outputs wm '("DP-1"))
                         (manage-sent wm)
                         (is (equal (list output) (mapcar #'monitor-output (wm-monitors wm)))
                             "not the one monitor's display"))
                       (check-format-14 wm windows pad-floats-p
                                        (format nil "released ~A" released-p))
                       wm))))
          (let ((text (saved-text (read-through (old-file "format-14" pad-floats-p)))))
            (is (string= text (saved-text (read-through text))))))))))

(test a-window-on-both-displays-is-on-both-again-when-one-returns-after-a-restart
  (loop for restart-when in '(:away :back)
        do (let* ((mint (alphabet-minter))
                  (window (snapshot-window mint "w"))
                  (wm (register-windows (two-monitor-wm :minter mint :tree `(share-h () ,window))
                                        window)))
             (tile-last (cell-of wm (current-context wm) "DP-2") window)
             (flet ((restart ()
                      (setf wm (restored-as-saved (saved-of (state-snapshot wm))))
                      (plug wm "DP-2")))
               (unplug wm "DP-1")
               (when (eq restart-when :away)
                 (restart))
               (plug wm "DP-1")
               (when (eq restart-when :back)
                 (restart)
                 (plug wm "DP-1"))
               (is (equal '("DP-1" "DP-2")
                          (holds-on wm (current-context wm)
                                    (window-identified wm "w")))
                   "restart ~(~A~)" restart-when)))))

;;; A display taken over: one that matches none, plugged in with none connected, is the one
;;; used last.

(defun connectors-of (wm)
  "The connectors of WM's monitors, sorted."
  (sort (mapcar #'monitor-connector (wm-monitors wm)) #'string<))

(defun layouts (wm)
  "What each cell of WM holds."
  (mapcar (lambda (cell) (list (cell-tree cell) (cell-floating cell) (cell-guests cell)))
          (wm-cells wm)))

(defun replaceable-wm ()
  "A WM on DP-1, 800 by 600, which has a strip of :A, :B, fullscreen, and :C, minimised,
floats :F, and shows the pad \"app\" with the keyboard in :P: (values WM SEAT PAD P)."
  (destructuring-bind (a b c f p) (adopted-windows :a :b :c :f :p)
    (let* ((wm (register-windows
                (make-pad-wm :pad "app" :pads (floats-in-box p) :pinned '()
                             :outputs '(("DP-1" (0 0 800 600)))
                             :tree `(run-h () ,a ,b ,c)
                             :floating (floats-in-box f))
                a b c f p))
           (seat (first (wm-seats wm)))
           (pad (find-context wm "app"))
           (cell (cell-of wm)))
      (mark-in-cell cell b :fullscreen :on)
      (mark-in-cell cell c :minimised :on)
      (focus-in-order seat cell (list b) wm)
      (summon-pad pad seat wm)
      (values wm seat pad p))))

(test a-display-taken-over-has-all-as-it-was
  (with-managed-displays
    (multiple-value-bind (wm seat pad p) (replaceable-wm)
      (let ((monitor (focused-monitor wm)))
        (manage-sent wm)
        (let ((before (layouts wm)))
          (is (eq p (keyboard-focus seat wm)) "fixture: the keyboard is not in the pad")
          (remove-outputs wm '("DP-1"))
          (manage-sent wm)
          (announce wm "DP-3" :description "another" :rect '(0 0 1000 700))
          (is (null (sizes-told (manage-sent wm))))
          (identify-outputs wm '("DP-3"))
          (let ((told (sizes-told (manage-sent wm))))
            (is (member '(:b 1000 700) told :test #'equal) "~S" told)
            (is (notany (lambda (size) (or (eql 800 (second size)) (eql 600 (third size))))
                        told)
                "~S" told))
          (is (equal (list monitor) (wm-monitors wm)))
          (is (equal '("DP-3") (connectors-of wm)))
          (is (equal "another" (monitor-description monitor)))
          (is (equalp before (layouts wm)))
          (is (eq pad (shown-pad wm monitor)))
          (is (eq p (keyboard-focus seat wm)))
          (settle-displays wm))))))

(test two-displays-gone-are-taken-over-by-one-and-come-back-as-they-can
  ;; gone one after the other, or in one sequence
  (dolist (gone '((("DP-2") ("DP-1")) (("DP-1" "DP-2"))))
    (let* ((wm (two-display-wm))
           (near (monitor-on wm "DP-1")))
      (dolist (connectors gone)
        (apply #'unplug wm connectors))
      (plug wm "DP-3")
      (is (eq near (monitor-on wm "DP-3")) "~A: not the one used last" gone)
      (is-on-displays wm '("DP-3" :a (:b "DP-2")) '("DP-2"))
      ;; another new one is new, and so is the old one while the one that took over stays
      (plug wm "DP-4")
      (plug wm "DP-1")
      (is-on-displays wm '("DP-3" :a (:b "DP-2")) '("DP-4") '("DP-1"))
      (plug wm "DP-2")
      (is-on-displays wm '("DP-3" :a) '("DP-2" :b) '("DP-4") '("DP-1")))))

(test the-old-display-has-its-layout-back-once-the-one-taken-over-from-it-is-gone
  (multiple-value-bind (wm) (two-display-wm)
    (let ((near (monitor-on wm "DP-1")))
      (unplug wm "DP-1" "DP-2")
      (plug wm "DP-3")
      (unplug wm "DP-3")
      (plug wm "DP-1")
      (is (eq near (monitor-on wm "DP-1")))
      (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-2")))))

(test of-two-unknown-displays-at-once-the-first-by-connector-has-taken-over
  (dolist (announced '(("DP-3" "DP-4") ("DP-4" "DP-3")))
    (multiple-value-bind (wm) (two-display-wm)
      (let ((near (monitor-on wm "DP-1")))
        (unplug wm "DP-1" "DP-2")
        (dolist (connector announced)
          (announce wm connector))
        (apply #'identify wm announced)
        (is (eq near (monitor-on wm "DP-3")) "~A" announced)
        (is-on-displays wm '("DP-3" :a (:b "DP-2")) '("DP-4"))))))

(test a-remembered-display-goes-before-one-that-has-taken-over-nothing
  ;; DP-0 sorts before DP-1, whose monitor it would have
  (multiple-value-bind (wm) (two-display-wm)
    (let ((near (monitor-on wm "DP-1")))
      (unplug wm "DP-1" "DP-2")
      (announce wm "DP-0")
      (announce wm "DP-1")
      (identify wm "DP-0" "DP-1")
      (is (eq near (monitor-on wm "DP-1")))
      (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-0")))))

(test an-unknown-display-has-taken-over-nothing-while-another-output-may-be-remembered
  ;; (FIRST SECOND): the order a new one and a remembered one are identified in
  (loop for (first second) in '(("DP-0" "DP-1") ("DP-1" "DP-0"))
        do (multiple-value-bind (wm) (two-display-wm)
             (let ((near (monitor-on wm "DP-1")))
               (unplug wm "DP-1" "DP-2")
               (announce wm "DP-0")
               (announce wm "DP-1")
               (identify wm first)
               (when (equal first "DP-0")
                 (is (equal '("DP-1" "DP-2") (connectors-of wm))))
               (identify wm second)
               (is (eq near (monitor-on wm "DP-1")) "~A first" first)
               (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-0"))))))

(test a-display-that-waits-has-taken-over-once-the-other-goes-unidentified
  ;; the other lacks its identity, or only its size
  (dolist (identified '(nil t))
    (multiple-value-bind (wm) (two-display-wm)
      (let ((near (monitor-on wm "DP-1")))
        (unplug wm "DP-1" "DP-2")
        (announce wm "DP-4" :rect (and identified '(0 0 0 0)))
        (when identified
          (identify wm "DP-4"))
        (plug wm "DP-3")
        (is (null (known-monitor wm "DP-3")) "identified ~A" identified)
        (unplug wm "DP-4")
        (is (eq near (monitor-on wm "DP-3")) "identified ~A" identified)
        (is-on-displays wm '("DP-3" :a (:b "DP-2")) '("DP-2"))))))

(test with-another-connected-none-is-taken-over
  ;; nor does a new display wait, though an output may be that of one that went
  (multiple-value-bind (wm) (two-display-wm)
    (unplug wm "DP-2")
    (announce wm "DP-4")
    (plug wm "DP-3")
    (is-on-displays wm '("DP-1" :a (:b "DP-2")) '("DP-2") '("DP-3"))))

(test a-held-display-taken-over-keeps-its-hold
  (multiple-value-bind (wm) (two-display-wm :contexts '((:name "web")))
    (let ((web (find-context wm "web"))
          (far (monitor-on wm "DP-2")))
      (hold wm web "DP-2")
      (use-other-display wm)
      (unplug wm "DP-1" "DP-2")
      (plug wm "DP-3")
      (is (eq far (monitor-on wm "DP-3")))
      (is (eq web (orrery.wm::monitor-context far wm))))))

(test a-held-display-taken-over-follows-once-toggle-hold-releases-it
  (with-manage-config
    (multiple-value-bind (wm) (two-display-wm :contexts '((:name "web")))
      (let ((web (find-context wm "web")))
        (run-command wm #'focus-output "DP-2")
        (run-command wm #'toggle-hold)
        (run-command wm #'switch-context web)
        (run-command wm #'focus-output "DP-2")
        (unplug wm "DP-1" "DP-2")
        (plug wm "DP-3")
        (is (not (eq web (current-context wm))) "the hold went with the old display")
        (run-command wm #'toggle-hold)
        (is (eq web (current-context wm)))
        (is (equal "DP-3" (monitor-connector (focused-monitor wm))))))))

(test a-display-held-by-toggle-hold-shows-its-context-again-when-it-returns
  ;; DP-2 holds "web", with :X or empty; meanwhile :X is in web's cell of DP-1, and a jump
  ;; there meets DP-1's own hold or none.
  (with-manage-config
    (loop for (window-p option host-held) in '((nil) (t) (t :refuse) (t :release t) (t :refuse t))
          do (multiple-value-bind (wm seat near) (two-display-wm :contexts '((:name "web")))
               (let ((web (find-context wm "web"))
                     (home (current-context wm))
                     (x (first (adopted-windows :x)))
                     (*jump-behind-hold* option))
                 (when window-p
                   (register-also wm x)
                   (tile-last (cell-of wm web "DP-2") x))
                 (run-command wm #'switch-context web)
                 (run-command wm #'focus-output "DP-2")
                 (run-command wm #'toggle-hold)
                 (run-command wm #'switch-context home)
                 (when host-held
                   (run-command wm #'toggle-hold))
                 (unplug wm "DP-2")
                 (is (equal (and window-p '((:x "DP-2"))) (on-display wm "DP-1" web)))
                 (is (equal '(:a (:b "DP-2")) (on-display wm "DP-1" home)))
                 (is (eq near (presented-cell wm)))
                 (cond ((and host-held (eq option :refuse))
                        (is-refused-unchanged wm "DP-1 is held" #'focus-window x))
                       (option
                        (is (null (command-warnings wm #'focus-window x)))
                        (is (equal (list x "DP-1") (keyboard-on wm seat)))))
                 (plug wm "DP-2")
                 (is (eq web (orrery.wm::monitor-context (monitor-on wm "DP-2") wm))
                     "~A ~A ~A" window-p option host-held)
                 (is (equal (and window-p '(:x)) (on-display wm "DP-2" web))))))))

(test a-chain-of-hosts-is-taken-over-at-its-end
  (let ((wm (worked-wm)))
    (unplug wm "DP-1")
    (unplug wm "DP-2")
    (unplug wm "DP-3")
    (let ((last-gone (monitor-on wm "DP-3")))
      (plug wm "DP-4")
      (is (eq last-gone (monitor-on wm "DP-4")))
      ;; what is owed to the monitor taken over is owed to it under its new name
      (is-on-displays wm '("DP-4" (:t "DP-4" "DP-1") (:s "DP-2" "DP-1") (:w "DP-1")))
      (plug wm "DP-2")
      (plug wm "DP-1")
      (is-on-displays wm '("DP-1" :w :s :t) '("DP-2" :s) '("DP-4" :t)))))

(defun restarted-from-file (text identifiers released-p)
  "A WM that has restored the restart file TEXT, its windows IDENTIFIERS, before any display
is announced; held and released when RELEASED-P: (values WM WINDOWS)."
  (multiple-value-bind (saved problem) (decode-restart-text text)
    (assert saved () "~A" problem)
    (multiple-value-bind (wm windows)
        (restoring-wm saved identifiers
                      :identify #'identity :held-p released-p
                      :minter (restored-minter saved :generate (alphabet-minter)))
      (restoring-sequence wm released-p)
      (values wm windows))))

(defun replace-display (wm)
  "Announce to WM a display no file names, identify it, and run what follows."
  (announce wm "HDMI-1" :description "another" :rect '(0 0 800 600))
  (manage-sent wm)
  (identify-outputs wm '("HDMI-1"))
  (manage-sent wm))

(test a-format-14-file-is-taken-over-by-a-different-display
  (with-managed-displays
    (dolist (released-p '(nil t))
      (multiple-value-bind (wm windows)
          (restarted-from-file (old-file "format-14" t) '("a" "f" "b" "p") released-p)
        (replace-display wm)
        (is (equal '("HDMI-1") (connectors-of wm)))
        (check-format-14 wm windows t (format nil "released ~A" released-p))))))

(test a-format-15-file-is-taken-over-by-a-different-display
  (with-managed-displays
    (dolist (released-p '(nil t))
      (let ((wm (restarted-from-file (restart-file-fixture "format-15")
                                     '("a" "b" "g" "f" "c" "p") released-p)))
        (let ((used-last (monitor-by-id wm "k7m2xpa"))
              (before (layouts wm)))
          (replace-display wm)
          (is (= 2 (length (wm-monitors wm))))
          (is (eq used-last (monitor-on wm "HDMI-1")) "released ~A" released-p)
          (is (eq used-last (monitor-host (monitor-on wm "DP-3"))))
          (is (equalp before (layouts wm))))))))

(test a-display-is-taken-over-by-the-retry-of-a-settling-that-failed
  (with-managed-displays
    (multiple-value-bind (wm) (two-display-wm)
      (let ((near (monitor-on wm "DP-1")))
        (remove-outputs wm '("DP-1" "DP-2"))
        (manage-sent wm)
        (announce wm "DP-3")
        (identify-outputs wm '("DP-3"))
        (let (sent)
          (is-fault-sound
           (with-fault ('orrery.wm::drop-settled-debts
                        :at :before
                        :witness (lambda () (connectors-of wm)))
             (setf sent (manage-sent wm))))
          (is (= 1 (asked-for sent))))
        (is (equal '("DP-1" "DP-2") (connectors-of wm)))
        (manage-sent wm)
        (is (eq near (monitor-on wm "DP-3")))
        (settle-displays wm)))))
