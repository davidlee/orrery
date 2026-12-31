;;;; Hiding and showing a tier of the display: what is drawn, who owns a window, where
;;;; each seat's keyboard goes, and what becomes of a window switch and of a drag.
(in-package #:orrery/tests)
(def-suite* tier-visibility :in :unit)

(defun tier-wm (a b f p &key (seats (list (make-seat :one) (make-seat :two)))
                              (tree (list 'share-h nil a b))
                              (floats (and f (list f))) (pins (and p (list p)))
                              (contexts '((:name "other"))) focus minter)
  "A WM of SEATS, TREE with FLOATS floating and PINS pinned in the pinned context,
CONTEXTS further, on a 100 by 100 area; every window it holds is registered."
  (make-pad-wm :seats seats :tree tree :floating (apply #'floats-in-box floats)
               :pinned (apply #'floats-in-box pins)
               :contexts contexts :pads '() :focus focus :minter minter
               :area '(0 0 100 100)))

(defun seat-keyboards (wm)
  "The keyboards of WM's seats, as a list."
  (mapcar (lambda (seat) (keyboard-focus seat wm)) (wm-seats wm)))

(test a-hidden-tier-gives-no-tier-and-keeps-its-windows
  (with-zero-style
    (loop for name in '(:floats :pinned)
          do (destructuring-bind (a b f p) (adopted-windows :a :b :f :p)
               (let* ((pinned (if (eq name :pinned) (floats-in-box p b) (floats-in-box p)))
                      (wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                          :floating (floats-in-box f) :pinned pinned
                                          :area '(0 0 100 100)))
                      (cell (if (eq name :pinned) (pinned-cell wm) (presented-cell wm)))
                      (window (if (eq name :pinned) p f)))
                 (register-windows wm a b f p)
                 (is-true (showing-cell window wm) "fixture: ~A not drawn" name)
                 (is (find (window-proxy window)
                           (calls-named :propose-dimensions (arranged wm)) :key #'second)
                     "fixture: no ~A size" name)
                 (let ((tiers (mapcar (lambda (tier) (cons (tier-cell tier) (tier-layer tier)))
                                      (wm-tiers wm)))
                       (windows (mapcar #'tier-windows (wm-tiers wm))))
                   (setf (tier-shown-p name wm) nil)
                   (is-false (tier-shown-p name wm) "~A still shown" name)
                   (is-false (find-if (lambda (tier)
                                        (member window (tier-windows tier) :test #'eq))
                                      (wm-tiers wm))
                             "a tier holds hidden ~A" name)
                   (is-false (member window (held-windows wm cell) :test #'eq) "its cell draws it")
                   (is-false (member window (owned-windows wm cell) :test #'eq) "its cell owns it")
                   (is-false (showing-cell window wm) "a cell shows it")
                   (is-true (member window (cell-windows cell) :test #'eq) "it left its cell")
                   (let ((requests (arranged wm)))
                     (is-false (find (window-proxy window)
                                     (calls-named :propose-dimensions requests)
                                     :key #'second)
                               "proposed hidden ~A" name)
                     (is-true (plan-placement (cell-plan cell) window) "it left the stored plan")
                     (is (equal '(:hide) (kinds (window-requests window (rendered wm))))
                         "render did more or less than hide it"))
                   (setf (tier-shown-p name wm) t)
                   (is-true (tier-shown-p name wm) "~A not shown again" name)
                   (is (equal tiers (mapcar (lambda (tier)
                                              (cons (tier-cell tier) (tier-layer tier)))
                                            (wm-tiers wm))) "other tiers")
                   (is (equal windows (mapcar #'tier-windows (wm-tiers wm))) "other windows in the tiers")))))))

(test a-hidden-pin-that-is-also-a-tile-goes-back-to-the-tiles
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                               :pinned (floats-in-box b) :area '(0 0 100 100)))
           (base (presented-cell wm))
           (pinned (pinned-cell wm)))
      (is-true (member b (owned-windows wm pinned) :test #'eq) "fixture: owned")
      (is (eq pinned (showing-cell b wm)) "fixture: shown")
      (setf (tier-shown-p :pinned wm) nil)
      (is-true (member b (owned-windows wm base) :test #'eq) "base owns b")
      (is (eq base (showing-cell b wm)) "base shows b"))))

(test hiding-the-pins-draws-no-tile-of-their-context
  ;; Only a restart file puts a tile there; no command does.
  (destructuring-bind (a p x) (adopted-windows :a :p :x)
    (let ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned (floats-in-box p) :area '(0 0 100 100))))
      (edit-tree (pinned-cell wm) (constantly (tree-of (list 'share-h nil x))))
      (loop for shown in '(t nil)
            do (setf (tier-shown-p :pinned wm) shown)
               (is-false (showing-cell x wm) "pins shown ~A: the tile is drawn" shown)))))

(test hidden-pins-are-still-planned
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :pinned (floats-in-box p) :area '(0 0 100 100)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (arranged wm)
        (is-true (orrery.wm::cell-plan-current-p wm pinned) "fixture: plan current")
        (setf (tier-shown-p :pinned wm) nil)
        (is-true (member pinned (shown-cells wm) :test #'eq) "shown cells")
        (is-false (member p (owned-windows wm base) :test #'eq) "base owns p")
        (move-float wm (pinned-context wm) p '(1/10 1/10 1/2 1/2))
        (is-false (orrery.wm::cell-plan-current-p wm pinned) "fixture: stale")
        (arranged wm)
        (is-true (orrery.wm::cell-plan-current-p wm pinned) "hidden plan stale")
        (setf (tier-shown-p :pinned wm) t)
        (is-true (orrery.wm::cell-plan-current-p wm pinned) "shown plan stale")))))

(test hiding-a-contexts-floats-leaves-the-others
  (destructuring-bind (a b fa fb p) (adopted-windows :a :b :fa :fb :p)
    (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                :floating (floats-in-box fa)
                :contexts (list (list :tree (list 'share-h nil b) :focus (list b)
                                      :floating (floats-in-box fb) :name "web"))
                :pinned (floats-in-box p) :area '(0 0 100 100)))
           (web (find-context wm "web")))
      (setf (tier-shown-p :floats wm) nil)
      (is-false (tier-shown-p :floats wm) "current floats shown")
      (is-true (context-floats-shown-p web) "web floats hidden")
      (orrery.wm::enter-context wm web)
      (is-true (tier-shown-p :floats wm) "web floats hidden once current")
      (is-true (member fb (held-windows wm (presented-cell wm)) :test #'eq) "web float")
      (setf (tier-shown-p :pinned wm) nil)
      (is-false (tier-shown-p :pinned wm) "pins still shown")
      (is-true (tier-shown-p :floats wm) "pins hid floats")
      (setf (tier-shown-p :pinned wm) t)
      (is-true (tier-shown-p :pinned wm) "fixture: pins hidden")
      (setf (tier-shown-p :floats wm) nil)
      (is-false (tier-shown-p :floats wm) "floats still shown")
      (is-true (tier-shown-p :pinned wm) "floats hid pins")
      (is-true (member p (held-windows wm (pinned-cell wm)) :test #'eq) "pinned"))))

(test a-shaded-floats-bar-is-hidden-with-its-layer
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((*style* (flat-barred-style))
           (wm (make-test-wm :tree (list 'share-h nil a) :area '(0 0 1000 600)
                             :floating (floats-in-box (list f :minimised :on)))))
      (loop for shown-p in '(t nil)
            do (setf (tier-shown-p :floats wm) shown-p)
               (arranged wm)
               (is (eq shown-p (some (lambda (tier)
                                       (and (find f (plan-bars (tier-plan tier))
                                                  :key #'bar-subject)
                                            t))
                                     (wm-tiers wm)))
                   "floats shown: ~A" shown-p)
               ;; minimising ends no membership: held as an open float would be
               (is (eq shown-p (and (member f (held-windows wm (presented-cell wm))
                                            :test #'eq)
                                    t))
                   "held, floats shown: ~A" shown-p)))))

(test tiles-may-be-placed-where-the-floats-are-hidden
  (let* ((wm (make-test-wm :floating (floats-in-box (boxed-window :f))))
         (context (current-context wm))
         (layers (context-layers context)))
    (is-true (orrery.wm::check-tiles-drawn context) "fixture: no tiles")
    (is (equal '(:tiled :floating) layers) "fixture: layers")
    (setf (tier-shown-p :floats wm) nil)
    (is-true (orrery.wm::check-tiles-drawn context) "tiles forbidden")
    (is (equal layers (context-layers context)) "layers changed")))

(test an-empty-tier-keeps-its-flag
  (loop for name in '(:floats :pinned)
        do (destructuring-bind (w) (adopted-windows :w)
             (let* ((wm (make-pinned-wm :pinned '() :area '(0 0 100 100)))
                    (cell (if (eq name :pinned) (pinned-cell wm) (presented-cell wm))))
               (setf (tier-shown-p name wm) nil)
               (is-false (tier-shown-p name wm) "empty ~A hidden" name)
               (is-false (cell-windows cell) "fixture: cell holds")
               (add-floats cell (floats-in-box w))
               (is-true (member w (cell-windows cell) :test #'eq) "fixture: added")
               (is-false (find-if (lambda (s) (member w (held-windows wm s) :test #'eq))
                                  (shown-cells wm))
                         "added float held in ~A" name)
               (is-false (tier-shown-p name wm) "adding float showed ~A" name)))))

(test the-setter-answers-the-value-stored
  (loop for name in '(:floats :pinned)
        do (let ((wm (make-pinned-wm)))
             (is (eq t (setf (tier-shown-p name wm) :yes)) ":yes ~A" name)
             (is (eq t (tier-shown-p name wm)) ":yes stored ~A" name)
             (is (eq t (setf (tier-shown-p name wm) :yes)) ":yes again ~A" name)
             (is (null (setf (tier-shown-p name wm) nil)) "NIL ~A" name)
             (is-false (tier-shown-p name wm) "NIL stored ~A" name)
             (is (null (setf (tier-shown-p name wm) nil)) "NIL again ~A" name)
             (is-false (tier-shown-p name wm) "NIL stored again ~A" name))))

(test the-pad-tier-is-the-pad-position
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p) :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm)))
      (let (result)
        (is-refused-unchanged wm "no pad is current"
         (lambda (shown) (setf result (setf (tier-shown-p :pad wm) shown))) t)
        (is (null result) "no current pad answered"))
      (summon-pad pad seat wm)
      (is-true (tier-shown-p :pad wm) "a summoned pad is not shown")
      (is (null (setf (tier-shown-p :pad wm) nil)) "hiding the pad answered true")
      (is-false (pad-shown-p wm) "the pad is still shown")
      (is-false (tier-shown-p :pad wm) "a hidden pad is shown")
      (let ((keyboard (multiple-value-list (keyboard-focus seat wm))))
        (is (eq t (setf (tier-shown-p :pad wm) t)) "showing the pad answered not T")
        (is-true (pad-shown-p wm) "the pad is still hidden")
        (is (equal keyboard (multiple-value-list (keyboard-focus seat wm)))
            "showing the pad moved the keyboard")))))

(test only-the-three-names-name-a-tier
  (let* ((wm (make-pad-wm))
         (flags (lambda () (mapcar (lambda (name) (tier-shown-p name wm))
                          '(:floats :pinned :pad))))
         (before (funcall flags)))
    (signals error (tier-shown-p :tiles wm))
    (signals error (setf (tier-shown-p :tiles wm) nil))
    (signals error (setf (tier-shown-p :tiles wm) t))
    (is (equal before (funcall flags)) "refused tier changed a flag")))

(test reveal-float-shows-the-floats-a-window-is-among
  (destructuring-bind (a b f g p q r o) (adopted-windows :a :b :f :g :p :q :r :o)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                :floating (floats-in-box f g) :pinned (floats-in-box f p b)
                :pads (floats-in-box q r)
                :contexts (list (list :name "other" :floating (floats-in-box o)))
                :area '(0 0 100 100)))
           (base (presented-cell wm)))
      (is-true (subsetp (list f p b) (cell-windows (pinned-cell wm)) :test #'eq)
               "fixture: pinned cell")
      (is-true (member q (cell-windows (cell-of wm "pad"))
                       :test #'eq) "fixture: pad lacks q")
      (loop for (window . expected) in (list (cons g t) (cons f t) (cons a nil)
                                             (cons p nil) (cons q nil)
                                             (cons b nil) (cons o nil)
                                             (cons nil nil))
            do (setf (tier-shown-p :floats wm) nil)
               (is-false (tier-shown-p :floats wm) "fixture: floats shown")
               (if expected
                   (is-true (floating-entry (cell-floating base) window)
                            "fixture: ~S not float" (and window (window-proxy window)))
                   (is-false (floating-entry (cell-floating base) window)
                             "fixture: ~S float" (and window (window-proxy window))))
               (when (eq window f)
                 (is (eq (pinned-cell wm) (showing-cell f wm)) "fixture: pin over f"))
               (let ((answer (reveal-float window wm)))
                 (is (eq answer expected) "reveal ~S => ~S not ~S"
                     (and window (window-proxy window)) answer expected))
               (if expected
                   (progn
                     (is-true (tier-shown-p :floats wm) "reveal hid floats")
                     (is-true (every (lambda (w) (member w (held-windows wm base) :test #'eq))
                                     (list f g)) "reveal left floats out"))
                   (is-false (tier-shown-p :floats wm) "reveal showed floats")))
      (setf (tier-shown-p :floats wm) t)
      (is-true (tier-shown-p :floats wm) "fixture: floats hidden")
      (let ((switch (start-pad-switch wm (list q r))))
        (is-true switch "fixture: no switch")
        (is-false (orrery.wm::pending-candidate (wm-seat wm) wm)
                  "fixture: candidate shown")
        (is (eq t (reveal-float g wm)) "reveal shown float")
        (is (eq switch (seat-switch (wm-seat wm))) "reveal ended switch")
        (is (eq t (setf (tier-shown-p :floats wm) t)) "set shown flag")
        (is-false (seat-switch (wm-seat wm)) "same value left preview")))))
;;; The keyboard, for every seat: rows of number, histories ((cell-role windows) ...),
;;; acts and expected keyboards; options :pins (window names, default p) and
;;; :pins-shown (default t).

(defparameter *tier-keyboard-rows*
  '((1 (:base (a b f)) ((:hide :floats)) (b))
    (2 (:base (f)) ((:hide :floats)) (nil))
    (3 (:base (a) :pin (p)) ((:hide :pinned)) ((a :base)))
    (4 (:pin (p)) ((:hide :pinned)) (nil))
    (5 (:base (f a)) ((:hide :floats)) (a))
    (6 (:base (a)) ((:hide :pinned) (:show :pinned)) (a a))
    (7 (:pin (p)) ((:hide :floats) (:show :floats)) (p p))
    (8 (:base (a b)) ((:show :pinned) (:hide :pinned)) (a b) :pins (b) :pins-shown nil)
    (9 (:base (a b)) ((:show :pinned) (:focus a) (:hide :pinned)) (a a a)
       :pins (b) :pins-shown nil)
    (10 (:base (b)) ((:show :pinned) (:hide :pinned)) (nil b) :pins (b) :pins-shown nil)
    (11 (:base (a f)) ((:hide :floats) (:show :floats)) (a f))
    (12 (:base (a f)) ((:hide :floats) (:focus b) (:show :floats)) (a b b))
    (13 (:base (a f)) ((:hide :floats) (:enter :other) (:enter :base) (:show :floats))
        (a - a a))
    (14 (:base (a) :pin (p)) ((:hide :pinned) (:show :pinned)) (a a))))

(defun run-tier-keyboard-row (row seat-index)
  "Run the keyboard ROW of *TIER-KEYBOARD-ROWS* on seat SEAT-INDEX, checking each
action leaves the keyboard where the row expects it."
  (destructuring-bind (name histories acts expected &key (pins '(p)) (pins-shown t)) row
    (destructuring-bind (a b f p) (adopted-windows :a :b :f :p)
      (let* ((by-name (list (cons 'a a) (cons 'b b) (cons 'f f) (cons 'p p)))
             (win (lambda (name) (cdr (assoc name by-name))))
             (wm (tier-wm a b f p :pins (mapcar win pins)))
             (seat (nth seat-index (wm-seats wm)))
             (base (presented-cell wm))
             (pin (pinned-cell wm))
             (base-context (current-context wm))
             (other (find-context wm "other"))
             (focused (loop for tail on histories by #'cddr append (second tail))))
        (unless pins-shown (setf (tier-shown-p :pinned wm) nil))
        (loop for (cell-role windows) on histories by #'cddr
              do (focus-in-order seat (if (eq cell-role :pin) pin base) (mapcar win windows)))
        (is (eq (funcall win (car (last focused))) (keyboard-focus seat wm))
            "fixture: row ~D starts elsewhere" name)
        (loop for action in acts for want in expected
              do (destructuring-bind (verb &optional argument) action
                   (ecase verb
                     (:hide (setf (tier-shown-p argument wm) nil))
                     (:show (setf (tier-shown-p argument wm) t))
                     (:focus (take-focus seat (funcall win argument) wm))
                     (:enter (orrery.wm::enter-context
                              wm (if (eq argument :base) base-context other)))))
                 (unless (eq want '-)
                   (multiple-value-bind (window cell) (keyboard-focus seat wm)
                     (let ((wanted (if (consp want) (first want) want))
                           (cell-role (and (consp want) (second want))))
                       (is (eq (funcall win wanted) window)
                           "row ~D, ~A: keyboard not ~S" name action wanted)
                       (when cell-role
                         (is (eq cell (if (eq cell-role :base) base pin))
                             "row ~D, ~A: not in ~A" name action cell-role))))))))))

(test hiding-the-tier-with-the-keyboard-falls-back
  (loop for row in *tier-keyboard-rows* when (<= 1 (first row) 4)
        do (dotimes (seat 2) (run-tier-keyboard-row row seat))))

(test hiding-or-showing-another-tier-leaves-the-keyboard
  (loop for row in *tier-keyboard-rows* when (<= 5 (first row) 7)
        do (dotimes (seat 2) (run-tier-keyboard-row row seat))))

(test pins-take-and-give-back-a-window-that-is-also-a-tile
  (loop for row in *tier-keyboard-rows* when (<= 8 (first row) 10)
        do (dotimes (seat 2) (run-tier-keyboard-row row seat))))

(test shown-floats-get-the-keyboard-only-when-first-in-the-history
  (loop for row in *tier-keyboard-rows* when (<= 11 (first row) 14)
        do (dotimes (seat 2) (run-tier-keyboard-row row seat))))

(test the-stored-history-outlives-a-hide
  (loop for name in '(:floats :pinned)
        do (destructuring-bind (a b f p) (adopted-windows :a :b :f :p)
             (let* ((wm (tier-wm a b f p :contexts '())) (seats (wm-seats wm))
                    (cell (if (eq name :pinned) (pinned-cell wm) (presented-cell wm)))
                    (window (if (eq name :pinned) p f)))
               (dolist (seat seats) (focus-in-order seat cell (list window)))
               (let ((before (mapcar (lambda (seat)
                                       (history-windows (seat-stored-history seat) cell))
                                     seats)))
                 (is (every (lambda (w) (member window w :test #'eq)) before)
                     "fixture: no ~A focus" name)
                 (setf (tier-shown-p name wm) nil)
                 (is (equal before (mapcar (lambda (seat)
                                      (history-windows (seat-stored-history seat) cell))
                                    seats))
                     "hiding ~A changed history" name))))))

(test both-seats-get-their-floats-back
  (destructuring-bind (a b f g) (adopted-windows :a :b :f :g)
    (let* ((wm (tier-wm a b f nil :pins '() :floats (list f g) :contexts '()))
           (base (presented-cell wm)))
      (focus-in-order (first (wm-seats wm)) base (list a f))
      (focus-in-order (second (wm-seats wm)) base (list b g))
      (is (equal (list f g) (seat-keyboards wm)) "fixture: not on floats")
      (setf (tier-shown-p :floats wm) nil)
      (is (equal (list a b) (seat-keyboards wm)) "hiding floats")
      (setf (tier-shown-p :floats wm) t)
      (is (equal (list f g) (seat-keyboards wm)) "showing floats"))))

(test a-context-whose-floats-were-hidden-gives-its-next-window
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (tier-wm a nil f nil :pins '() :tree (list 'share-h nil a)
                        :contexts (list (list :name "two"))))
           (seats (wm-seats wm))
           (home (current-context wm))
           (home-cell (cell-of wm home))
           (two (find-context wm "two")))
      (orrery.wm::enter-context wm two)
      (dolist (seat seats) (focus-in-order seat home-cell (list a f)))
      (is (every (lambda (seat) (eq f (seat-focus seat home-cell wm))) seats)
          "fixture: no home float focus")
      (is-true (and (eq two (current-context wm)) (context-floats-shown-p two))
               "fixture: two not current with floats")
      (setf (context-floats-shown-p home) nil)
      (orrery.wm::enter-context wm home)
      (is (equal (list a a) (seat-keyboards wm)) "entering home"))))

(test a-seat-in-an-overlay-keeps-a-hidden-float-first
  (destructuring-bind (a b f p) (adopted-windows :a :b :f :p)
    (let* ((wm (tier-wm a b f p)) (one (first (wm-seats wm))) (two (second (wm-seats wm)))
           (home (current-context wm))
           (base (cell-of wm home))
           (pin (pinned-cell wm))
           (other (find-context wm "other")))
      (focus-in-order one base (list a f))
      (focus-in-order two base (list a f))
      (focus-in-order one pin (list p))
      (is (equal (list p f) (seat-keyboards wm)) "fixture: not pin and float")
      (setf (tier-shown-p :floats wm) nil)
      (orrery.wm::enter-context wm other)
      (orrery.wm::enter-context wm home)
      (setf (tier-shown-p :pinned wm) nil)
      (is (equal (list a a) (seat-keyboards wm)) "hiding pins")
      (setf (tier-shown-p :floats wm) t)
      (is (equal (list f a) (seat-keyboards wm)) "showing floats"))))

(test hiding-a-previewed-windows-tier-ends-the-switch
  ;; Spec fields: name, pins, floats, pins-shown, target, other, cell-role, tier, value.
  (dolist (spec '(("pin" (:p :q) () t :p :q :pin :pinned nil)
                  ("float" () (:f) t :f :a :base :floats nil)
                  ("hidden pin" (:b) () nil :b :a :base :pinned t)))
    (destructuring-bind (name pins floats pins-shown target other cell-role tier value) spec
      (loop for seat-index below 2
            do (loop for control in '(nil t)
                     do (let* ((by-name (windows-by-name :a :b :f :p :q))
                               (preview (if control :a target))
                               (previous (if control :b other)))
                          (labels ((window (name) (cdr (assoc name by-name)))
                                   (ws (names) (mapcar #'window names)))
                            (let* ((wm (tier-wm (window :a) (window :b) nil nil :contexts '()
                                                :floats (ws floats) :pins (ws pins)))
                                   (seat (nth seat-index (wm-seats wm)))
                                   (cell (if (and (not control) (eq cell-role :pin))
                                             (pinned-cell wm) (presented-cell wm))))
                              (unless pins-shown (setf (tier-shown-p :pinned wm) nil))
                              (focus-in-order seat cell (ws (list preview previous)))
                              (start-switching seat cell)
                              (multiple-value-bind (focused where) (keyboard-focus seat wm)
                                (is (and (eq focused (window preview)) (eq where cell))
                                    "fixture: ~A not previewing ~S" name preview))
                              (let ((switch (seat-switch seat)))
                                (is-true switch "fixture: ~A no switch" name)
                                (setf (tier-shown-p tier wm) value)
                                (if control
                                    (is (and (eq switch (seat-switch seat)) (eq (window preview)
                                                 (keyboard-focus seat wm)))
                                        "~A: ~A ended untouched preview" name tier)
                                    (is-false (seat-switch seat) "~A: ~A kept preview ~S"
                                              name tier preview)))))))))))

(defun focus-events-of-hiding-the-floats (one two)
  "The windows named by the focus events between the snapshots taken before and after
the floats hide, in a WM of two seats with tiles a and b and float f, whose seats focused
ONE and TWO, names, most recent last; and the name of the second seat's keyboard then."
  (let* ((mint (alphabet-minter))
         (windows (mapcar (lambda (name) (cons name (snapshot-window mint name)))
                          '("a" "b" "f")))
         (by-name (lambda (name) (cdr (assoc name windows :test #'equal))))
         (wm (tier-wm (funcall by-name "a") (funcall by-name "b")
                      (funcall by-name "f") nil :pins '() :contexts '() :minter mint))
         (seats (wm-seats wm)))
    (loop for seat in seats for names in (list one two)
          do (focus-in-order seat (presented-cell wm) (mapcar by-name names)))
    (flet ((snapshot () (focus-sent wm) (orrery.wm::settle-keyboards wm) (state-snapshot wm))
           (name-of (id)
             (car (find id windows :key (lambda (p) (window-id (cdr p))) :test #'equal))))
      (let ((old (snapshot)))
        (setf (tier-shown-p :floats wm) nil)
        (values (loop for event in (change-events old (snapshot))
                      when (eq :focus (first event))
                        collect (name-of (getf (getf (rest event) :window) :id)))
                (name-of (window-id (keyboard-focus (second seats) wm))))))))

(test hiding-the-focused-tier-sends-a-focus-event
  (is (equal '("a") (focus-events-of-hiding-the-floats '("a" "f") '("b")))))

(test hiding-another-seats-tier-sends-no-focus-event
  (multiple-value-bind (events second-seat)
      (focus-events-of-hiding-the-floats '("a") '("b" "f"))
    (is (null events))
    (is (equal "b" second-seat) "second seat moved")))

(test hiding-the-floats-ends-a-floats-drag
  (with-drag-session
    (loop for (command point) in (list (list 'drag-under-pointer *grab-point*)
                                       (list 'drag-resize *right-of-the-float*))
          for wm = (grab-ready-wm :floating *middle-float*)
          for seat = (first (wm-seats wm))
          for f = (window-in wm 'f)
          for cell = (presented-cell wm)
          for start = (plan-box (cell-plan cell) f)
          do (setf (seat-pointer-position seat) point)
             (is (drag-p (grabbed wm seat command)) "fixture: ~S no drag" command)
             (moved-sent wm seat '(550 . 350))
             (let* ((stepped (plan-box (cell-plan cell) f)) (sent (manage-after-posting
                           wm (lambda () (setf (tier-shown-p :floats wm) nil)))))
               (is (not (equalp start stepped)) "fixture: step left box")
               (is (and (equalp stepped (floating-box cell f))
                        (equalp stepped (plan-box (cell-plan cell) f)))
                   "hiding floats moved box")
               (is (equal '((:op-end :seat)) (calls-named :op-end sent)) "op-end")
               (is (eq :ending (seat-drag seat)) "drag slot running"))
             (let ((wm (grab-ready-wm :floating *middle-float*)))
               (setf (seat-pointer-position (first (wm-seats wm))) point)
               (is (eq :running (drag-after wm command
                                   (lambda () (setf (tier-shown-p :pinned wm) nil))))
                   "hiding pins ended float drag")))
    (loop for (tier answer) in '((:pinned :ended) (:floats :running))
          for wm = (pinned-grab-wm)
          do (is (eq answer (drag-after wm 'drag-under-pointer
                                 (lambda () (setf (tier-shown-p tier wm) nil))))
                 "pin drag under ~A" tier))))

(test hiding-the-floats-leaves-a-swap-running
  ;; Alt form (EX-12): the tile carry runs on when the floats are hidden; with
  ;; Alt held across the frame that stores the :swap proposal, the drop swaps.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no swap drag")
      (is (null (calls-named :op-end (manage-after-posting
                                      wm (lambda () (setf (tier-shown-p :floats wm) nil)))))
          "hiding floats ended swap")
      (rendered wm)
      (holding-alt seat t)
      (moved-sent wm seat *over-b-beneath-the-float*)
      (is (drag-p (seat-drag seat)) "fixture: the carry ended before the drop")
      (let ((sent (drop-sent wm seat *over-b-beneath-the-float*)))
        (is (equal '(share-h () b a) (proxy-form wm)) "drop did not swap")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)) "drop op-end")))
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (grabbed wm seat #'drag-under-pointer)
      (holding-alt seat t)
      (moved-sent wm seat *over-b-beneath-the-float*)
      (drop-sent wm seat *over-b-beneath-the-float*)
      (is (equal '(share-h () f b) (proxy-form wm))
          "drop swapped with the float over b"))
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (first (wm-seats wm)))
           (a (window-in wm 'a))
           (width (lambda ()
                    (let ((*wm* wm))
                      (rect-width (placement-rect (plan-placement (fresh-plan wm) a)))))))
      (setf (seat-pointer-position seat) '(450 . 50))
      (is (drag-p (grabbed wm seat #'drag-resize)) "fixture: no resize drag")
      (is (null (calls-named :op-end (manage-after-posting
                                      wm (lambda () (setf (tier-shown-p :floats wm) nil)))))
          "hiding floats ended resize")
      (let ((before (funcall width)))
        (moved-sent wm seat '(550 . 50))
        (is (< before (funcall width)) "no resize step after hide")))))

(test a-drop-in-the-batch-of-the-hide-drops-nothing
  ;; Alt form (EX-12): each row holds Alt across the frame that stores a
  ;; proposal; a release in the same batch as the hide is refused by the
  ;; DISPLAY-AS-RENDERED-P release guard, while a render between them lets the
  ;; next frame store the :swap over b and its release apply it.
  (with-drag-session
    (loop for render-between in '(nil t)
          for wm = (grab-ready-wm :floating *middle-float* :focus '(f a))
          for seat = (first (wm-seats wm))
          do (setf (seat-pointer-position seat) *left-of-the-float*)
             (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no swap drag")
             (holding-alt seat t)
             (if render-between
                 (progn
                   (manage-after-posting wm (lambda () (setf (tier-shown-p :floats wm) nil)))
                   (rendered wm)
                   (moved-sent wm seat *over-b-beneath-the-float*)
                   (drop-sent wm seat *over-b-beneath-the-float*))
                 (progn
                   (moved-sent wm seat *over-b-beneath-the-float*)
                   (drop-sent wm seat *over-b-beneath-the-float*
                              (lambda () (setf (tier-shown-p :floats wm) nil)))))
             (is (eq render-between (equal '(share-h () b a) (proxy-form wm)))
                 "render between ~A" render-between))))

(test showing-pins-with-a-maximised-float-leaves-a-drag-running
  ;; the pin has no focus, so it shows no zoom and covers no tile
  (with-drag-session
    (dolist (command '(drag-resize drag-under-pointer))
      (dolist (mark '(nil (:maximized :on)))
        (let* ((wm (pinned-grab-wm :pinned (list (list 'p *float-box* mark))
                                   :pinned-focus '(p)))
               (seat (first (wm-seats wm)))
               (a (window-in wm 'a)))
          (setf (tier-shown-p :pinned wm) nil)
          (let ((*wm* wm)) (manage-sent wm) (rendered wm))
          (setf (seat-pointer-position seat) '(450 . 50))
          (is (eq a (keyboard-focus seat wm)) "fixture: keyboard not on a")
          (is (eq :running (drag-after wm command
                                       (lambda () (setf (tier-shown-p :pinned wm) t))))
              "~S with mark ~S" command mark)
          (is (eq a (keyboard-focus seat wm)) "showing pins moved keyboard"))))))

(test showing-pins-ends-the-drag-of-a-tile-that-is-also-pinned
  (with-drag-session
    (loop for command in '(drag-resize drag-under-pointer)
          do (loop for (pinned answer) in '((b :ended) (p :running))
                   do (dotimes (seat-index 2)
                        (let* ((wm (pinned-grab-wm :form '(share-h () a b)
                                    :pinned (floats-in-box pinned)
                                    :seats (list (make-seat :one) (make-seat :two))
                                    :focus '(a)))
                               (seat (nth seat-index (wm-seats wm)))
                               (b (window-in wm 'b)))
                          (setf (tier-shown-p :pinned wm) nil)
                          (let ((*wm* wm)) (manage-sent wm) (rendered wm))
                          (setf (seat-pointer-position seat) '(550 . 50))
                          (is (eq answer (drag-after wm command (lambda ()
                                                (setf (tier-shown-p :pinned wm) t))
                                              seat))
                              "~S, seat ~D, pin ~A" command seat-index pinned)
                          (is (member b (cell-windows (presented-cell wm)) :test #'eq)
                              "base lost b")))))))

(test showing-or-hiding-pins-ends-a-resize-and-leaves-a-move-running
  ;; Reversed (EX-7, DEC-375): toggling the pins is an edit by others and leaves
  ;; a tile carry live even when a pinned tile is in the history; a :resize
  ;; still ends in those rows.
  (with-drag-session
    (loop for command in '(drag-resize drag-under-pointer)
          do (loop for (focus resize-answer) in '(((c a b) :ended) ((c b a) :ended)
                                                  ((b c a) :ended) ((c a) :running))
                   for answer = (if (eq command 'drag-resize) resize-answer :running)
                   do (loop for (shown-p value) in '((nil t) (t nil))
                            do (let* ((wm (pinned-grab-wm :form '(share-h () a b c)
                                           :pinned (floats-in-box 'b)
                                           :focus focus))
                                      (seat (first (wm-seats wm))))
                                 (unless shown-p (setf (tier-shown-p :pinned wm) nil))
                                 (let ((*wm* wm)) (manage-sent wm) (rendered wm))
                                 (setf (seat-pointer-position seat) '(300 . 50))
                                 (is (eq answer (drag-after wm command (lambda ()
                                                       (setf (tier-shown-p :pinned wm) value))))
                                     "~A, focus ~S, pins ~A" command focus shown-p)))))))

(test a-hidden-fullscreen-float-shows-no-zoom
  (with-drag-session
    (dolist (zoom '(:fullscreen :maximized))
      (let* ((wm (grab-ready-wm :floating (list (list 'f *float-box* (list zoom :on)))
                                :focus '(a f)))
             (seat (first (wm-seats wm)))
             (starts (lambda ()
                       (let ((sent (grab-sent wm seat)))
                         (and (calls-named :op-start-pointer sent)
                              (drag-p (seat-drag seat)))))))
        (is-false (funcall starts) "~A: zoomed float started drag" zoom)
        (let ((sent (manage-after-posting wm (lambda () (setf (tier-shown-p :floats wm) nil))
                     (press-work seat *grab-button*))))
          (is (and (null (calls-named :op-start-pointer sent))
                   (null (seat-drag seat))) "~A: hide batch drag" zoom))
        (is (null (plan-zooms (cell-plan (presented-cell wm)))) "~A: still zoom" zoom)
        (is-false (funcall starts) "~A: drag before render" zoom)
        (rendered wm)
        (is (funcall starts) "~A: no drag after render" zoom)))))

(test a-pad-shown-again-leaves-a-resize-running
  ;; the pad was fullscreen while it had the focus, and its stored plan still says so;
  ;; shown again above the focus, it covers nothing
  (with-drag-session
    (destructuring-bind (a b w) (adopted-windows :a :b :w)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                              :pinned '() :pads (floats-in-box w)
                              :area '(0 0 1000 600)))
             (pad (find-context wm "pad"))
             (pad-cell (cell-of wm pad))
             (seat (first (wm-seats wm))))
        (mark-in-cell pad-cell w :fullscreen :on)
        (summon-pad pad seat wm)
        (let ((*wm* wm)) (manage-sent wm))
        (setf (tier-shown-p :pad wm) nil)
        (let ((*wm* wm)) (manage-sent wm) (rendered wm))
        (is-true (plan-zooms (cell-plan pad-cell)) "fixture: no zoom")
        (setf (seat-pointer-position seat) *grab-point*)
        (is (drag-p (grabbed wm seat #'drag-resize)) "fixture: no resize drag")
        (let* ((width (lambda ()
                        (third (window-form (cell-plan (presented-cell wm)) a))))
               (before (funcall width))
               (sent (manage-after-posting
                      wm (lambda () (setf (tier-shown-p :pad wm) t))
                      (lambda ()
                        (multiple-value-call #'drag-step seat
                          (total-motion-to (seat-drag seat) '(550 . 300)))))))
          (is (not (= before (funcall width))) "step did not resize a")
          (is (drag-p (seat-drag seat)) "the resize ended")
          (is (null (calls-named :op-end sent))))))))

(test a-new-window-arrives-in-view-with-the-floats-hidden
  (loop for hidden in '(t nil)
        do (destructuring-bind (a f p) (adopted-windows :a :f :p)
             (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                        :floating (floats-in-box f)
                                        :pinned (floats-in-box p) :area '(0 0 100 100)))
                    (cell (presented-cell wm)))
               (register-windows wm a f p)
               (when hidden
                 (setf (tier-shown-p :floats wm) nil (tier-shown-p :pinned wm) nil))
               (let ((new (announce-through-river wm (make-instance 'rwm:river-window-v1))))
                 (adopt-windows wm)
                 (is-true (member new (tree-windows (cell-tree cell)) :test #'eq)
                          "~A: not tile" hidden)
                 (is-true (member new (held-windows wm cell) :test #'eq) "~A: not held" hidden)
                 (is (eq new (primary-focus wm)) "~A: no keyboard" hidden)
                 (when hidden
                   (is-false (tier-shown-p :floats wm) "arrival wrote floats")
                   (is-false (tier-shown-p :pinned wm) "arrival wrote pinned")))))))

(test a-claimed-window-arrives-in-its-pad-with-the-floats-hidden
  (destructuring-bind (a f p) (adopted-windows :a :f :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :floating (floats-in-box f) :pinned (floats-in-box p)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (box '(1/4 1/4 1/2 1/2)))
      (setf (tier-shown-p :floats wm) nil (tier-shown-p :pinned wm) nil)
      (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box box :lifetime 100 :wm wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (is-true (floating-in-p wm pad window) "not in pad")
        (is-false (member window (cell-windows (presented-cell wm)) :test #'eq)
                  "also in presented cell")
        (is-false (tier-shown-p :floats wm) "arrival wrote floats")
        (is-false (tier-shown-p :pinned wm) "arrival wrote pinned")))))

(test a-blank-context-the-sequence-opens-shows-its-floats
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (contexts-wm (list a)))
           (filled (trailing-context wm)))
      (switch-to-context wm filled)
      (setf (tier-shown-p :floats wm) nil)
      (is-false (tier-shown-p :floats wm) "fixture: floats shown")
      (attach-to-context wm (current-seat wm) (list a) filled)
      (let ((blank (trailing-context wm)))
        (is (not (eq filled blank)) "fixture: the sequence opened no context")
        (switch-to-context wm blank)
        (is-true (tier-shown-p :floats wm) "blank hides floats")))))

(test the-lock-does-not-read-the-flag
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                             :floating (floats-in-box f) :area '(0 0 100 100))))
      (register-windows wm a f)
      (setf (tier-shown-p :floats wm) nil)
      (is (eq a (primary-focus wm)) "fixture: not on a")
      (apply #'manage-after-posting wm
             (session-event-work wm #'rwm:river-window-manager-v1-session-locked))
      (is-true (wm-locked-p wm) "lock did not take")
      (is-false (tier-shown-p :floats wm) "lock showed floats")
      (apply #'manage-after-posting wm
             (session-event-work wm #'rwm:river-window-manager-v1-session-unlocked))
      (is-false (tier-shown-p :floats wm) "unlock showed floats")
      (is (eq a (primary-focus wm)) "keyboard after unlock"))))

;;; The commands and the query

(test the-tier-commands-show-hide-and-toggle-each-tier
  (destructuring-bind (a f p w) (adopted-windows :a :f :p :w)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :floating (floats-in-box f) :pinned (floats-in-box p)
                            :pads (floats-in-box w) :area '(0 0 100 100)))
           (pad (find-context wm "pad")))
      (summon-pad pad (wm-seat wm) wm)
      (dolist (tier '(:floats :pinned :pad))
        (loop for (command . expected) in
              (list (cons #'hide-tier nil)
                    (cons #'hide-tier nil)
                    (cons #'show-tier t)
                    (cons #'show-tier t)
                    (cons #'toggle-show-tier nil)
                    (cons #'toggle-show-tier t))
              do (let ((answer (run-command wm command tier)))
                   (is (eq answer expected) "~S ~A => ~S, not ~S"
                       command tier answer expected)
                   (is (eq expected (tier-shown-p tier wm))
                       "~S ~A left ~A ~S" command tier tier
                       (tier-shown-p tier wm))
                   (dolist (other (remove tier '(:floats :pinned :pad)))
                     (is-true (tier-shown-p other wm)
                              "~S ~A hid ~A" command tier other))))))))

(test showing-the-pad-tier-with-no-current-pad-is-refused
  (let ((wm (make-pad-wm :pads '() :area '(0 0 100 100))))
    (dolist (command (list #'show-tier #'toggle-show-tier))
      (let ((answer :unset))
        (is-refused-unchanged wm "no pad is current"
                              (lambda (tier)
                                (setf answer (funcall command tier)))
                              :pad)
        (is (null answer) "~S answered ~S" command answer)))))

(test hiding-a-hidden-tier-runs-no-departures
  (destructuring-bind (q r) (adopted-windows :q :r)
    (let ((wm (make-pad-wm :pinned '() :pads (floats-in-box q r)
                           :area '(0 0 100 100))))
      (dolist (tier '(:floats :pinned :pad))
        (setf (tier-shown-p tier wm) nil)
        (let ((switch (start-pad-switch wm (list q r))))
          (is-true switch "fixture: no switch")
          (is (null (run-command wm #'hide-tier tier)) "hide-tier answered not NIL")
          (is (eq switch (seat-switch (wm-seat wm))) "hide-tier ended hidden switch")
          (setf (tier-shown-p tier wm) nil)
          (is-false (seat-switch (wm-seat wm)) "setter left hidden switch"))))))

(test the-tiers-query-reports-the-three-flags
  (flet ((wm (&key pad (hidden '()))
           (let ((wm (make-pad-wm :area '(0 0 100 100))))
             (when pad
               (summon-pad (find-context wm "pad") (wm-seat wm) wm))
             (dolist (tier hidden)
               (setf (tier-shown-p tier wm) nil))
             wm))
         (flags (wm)
           (loop for item in (served-items wm "tiers")
                 collect (list (item-field item "tier")
                               (item-field item "shown"))))
         (snapshot-flags (wm)
           (loop for tier in (getf (rest (first (change-events nil (state-snapshot wm))))
                                   :tiers)
                 collect (list (wire-name (getf tier :tier)) (getf tier :shown)))))
    (loop for (name wm expected) in
          (list (list "all shown" (wm :pad t)
                      '(("floats" t) ("pinned" t) ("pad" t)))
                (list "floats hidden" (wm :pad t :hidden '(:floats))
                      '(("floats" nil) ("pinned" t) ("pad" t)))
                (list "pinned hidden" (wm :pad t :hidden '(:pinned))
                      '(("floats" t) ("pinned" nil) ("pad" t)))
                (list "pad hidden" (wm :pad t :hidden '(:pad))
                      '(("floats" t) ("pinned" t) ("pad" nil)))
                (list "no pad" (wm)
                      '(("floats" t) ("pinned" t) ("pad" nil))))
          do (is (equal expected (flags wm)) "~A: ~S" name (flags wm))
             (is (equal expected (snapshot-flags wm))
                 "~A, the snapshot event: ~S" name (snapshot-flags wm)))
    (let ((lines (served-items (wm :pad t :hidden '(:pinned)) "tiers" :lines-p t)))
      (is (equal (list (format nil "floats~Ctrue" #\Tab)
                       (format nil "pinned~Cfalse" #\Tab)
                       (format nil "pad~Ctrue" #\Tab))
                 lines)
          "~S" lines))))

;;; pin and unpin (SL-035 PHASE-05). PLACED-WINDOW-WM has the keyboard on its
;;; window x.

(test pinning-shows-the-pins
  ;; (places hidden outcome): PIN-WINDOW moves and shows nothing; PIN shows the pins
  ;; too, and never the floats the window leaves.
  (with-zero-style
    (loop for (places hidden outcome) in '(((:tile) (:pinned :floats) :moved)
                                           ((:float) (:pinned) :moved)
                                           ((:tile :pin) (:pinned :floats) :detached)
                                           ((:pin) (:floats) :unchanged))
          do (loop for (command pins-shown-p) in `((pin-window ,(not (member :pinned hidden)))
                                                   (pin t))
                   do (multiple-value-bind (wm a x)
                          (placed-window-wm places :hidden hidden :focused-p t)
                        (declare (ignore a))
                        (multiple-value-bind (warnings answer)
                            (warnings-from (lambda () (run-command wm command)))
                          (is (null warnings) "~A ~A: said ~S" command places warnings)
                          (is (eq outcome answer) "~A ~A: answered ~S" command places answer))
                        (is (equal (list (pinned-context wm)) (window-contexts wm x))
                            "~A ~A: not in the pins alone" command places)
                        (is-true (floating-in-p wm (pinned-context wm) x)
                                 "~A ~A: no float" command places)
                        (is (eq pins-shown-p (tier-shown-p :pinned wm)) "~A ~A: pins" command places)
                        (is (eq (and pins-shown-p (pinned-cell wm)) (showing-cell x wm))
                            "~A ~A: in view or not" command places)
                        (is (eq (null (member :floats hidden)) (tier-shown-p :floats wm))
                            "~A ~A: floats" command places))))))

(test a-pinned-window-keeps-its-box
  (multiple-value-bind (wm a x) (placed-window-wm '(:float) :focused-p t)
    (declare (ignore a))
    (let ((box (rect 1/10 1/10 1/5 1/5)))
      (setf (floating-box (presented-cell wm) x) box)
      (run-command wm #'pin-window)
      (is (equalp box (floating-box (pinned-cell wm) x))))))

(test a-refused-pin-changes-nothing
  ;; Closed before the reap; then an output without an area: no box can be lifted.
  (with-zero-style
    (loop for (closed-p area message) in '((t (0 0 100 100) "nothing moved")
                                           (nil (0 0 0 0) "could not be floated"))
          do (dolist (command (list #'pin-window #'pin))
               (multiple-value-bind (wm a x)
                   (placed-window-wm '(:tile) :hidden '(:pinned :floats) :focused-p t :area area)
                 (declare (ignore a))
                 (setf (window-closed-p x) closed-p)
                 (is-refused-unchanged wm message command)
                 (is-true (tree-child (cell-tree (presented-cell wm)) x) "no tile now")
                 (is-false (tier-shown-p :pinned wm) "pins shown")
                 (is-false (tier-shown-p :floats wm) "floats shown"))))))

(test pinning-nothing-does-nothing
  (multiple-value-bind (wm a x) (placed-window-wm '(:other-float) :hidden '(:pinned))
    (is (equal '(() nil)
               (multiple-value-list (warnings-from (lambda () (run-command wm #'pin-window x)))))
        "a window no shown cell holds")
    (is (equal (list (find-context wm "other")) (window-contexts wm x)) "it moved")
    (run-command wm #'detach-window a)
    (dolist (command (list #'pin-window #'pin #'unpin))
      (is (equal '(() nil)
                 (multiple-value-list (warnings-from (lambda () (run-command wm command)))))
          "~A without a focused window" command))
    (is-false (tier-shown-p :pinned wm) "pins shown")))

(test unpin-says-what-the-move-did
  (loop for (places outcome message) in
        '(((:pin) :moved "unpin: moved window ~A into the current context.")
          ((:pin :tile) :detached
           "unpin: the current context already held window ~A; only unpinned it.")
          ((:pin :float) :detached
           "unpin: the current context already held window ~A; only unpinned it."))
        do (multiple-value-bind (wm a x) (placed-window-wm places :focused-p t)
             (declare (ignore a))
             (is (equal (list (list (format nil message (window-id x))) outcome)
                        (multiple-value-list
                         (warnings-from (lambda () (run-command wm #'unpin)))))
                 "~A: message and answer" places)
             (is (equal (list (current-context wm)) (window-contexts wm x)) "~A: contexts" places)))
  (dolist (hidden '(() (:pinned)))
    (let ((wm (placed-window-wm '(:tile) :hidden (cons :floats hidden) :focused-p t)))
      (is-refused-unchanged wm "not in the source" #'unpin)
      (is-false (tier-shown-p :floats wm) "floats shown"))))

(test unpinning-into-hidden-floats-keeps-the-keyboard-on-the-window
  ;; a comes first in the base's history, so a fallback would show.
  (dolist (seats-before '(() (:other)))
    (dolist (places '((:pin) (:pin :float)))
      (dolist (command (list #'unpin #'move-window))
        (let ((seat (make-seat :commanding)))
          (multiple-value-bind (wm a x)
              (placed-window-wm places :hidden '(:floats) :focused-p t
                                       :seats (append (mapcar #'make-seat seats-before)
                                                      (list seat)))
            (declare (ignore a))
            (warnings-from (lambda () (run-command-as wm seat command)))
            (is-true (tier-shown-p :floats wm) "~A: floats hidden" places)
            (is (equal (list x (presented-cell wm)) (multiple-value-list (keyboard-focus seat wm)))
                "~A: the keyboard left the window" places)))))))

(test pinning-a-previewed-window-into-shown-pins-ends-the-preview
  ;; Either seat previews x while the first pins it.
  (dolist (seats '(1 2))
    (let ((previewing (make-seat :previewing)))
      (multiple-value-bind (wm a x)
          (placed-window-wm '(:tile) :focused-p t
                                     :seats (append (when (= seats 2) (list (make-seat :one)))
                                                    (list previewing)))
        (take-focus previewing a wm)
        (start-switching previewing (presented-cell wm))
        (is (eq x (keyboard-focus previewing wm)) "fixture: no preview")
        (is (eq :moved (run-command wm #'pin-window x)) "not pinned")
        (run-command wm #'show-tier :pinned)
        (is (null (seat-switch previewing)) "~A seats: the switch is pending" seats)
        (is (equal (list a (presented-cell wm))
                   (multiple-value-list (keyboard-focus previewing wm)))
            "~A seats: the keyboard is not on the committed focus" seats)))))

(defun is-gesture-after-moving (kept-p preview call places hidden
                                &key same-seat-p (keyboard :a))
  "Check that a switch and a step that preview the window PREVIEW are kept, or without
KEPT-P ended, when CALL takes the window x out of one of PLACES with the tiers HIDDEN
hidden, and that the previewing seat's keyboard is then on KEYBOARD. CALL is a command
and its arguments, :X standing for x and :PINS for the pinned context. Another seat runs
it, or with SAME-SEAT-P the previewing one."
  (dolist (gesture '(:switch :step))
    (let* ((moving (make-seat :moving))
           (previewing (if same-seat-p moving (make-seat :previewing)))
           (wm (placed-window-wm places
                                 :hidden hidden :focused-p t
                                 :seats (remove-duplicates (list previewing moving))))
           (label (format nil "~S from ~S, ~S hidden, a ~(~A~) on ~S, ~:[another~;the same~] seat"
                          call places hidden gesture preview same-seat-p)))
      ;; the committed focus is the one of a and x that is not previewed
      (dolist (name (if (eq preview :x) '(:x :a) '(:a :x)))
        (take-focus previewing (called wm name) wm))
      (start-previewing wm previewing gesture preview)
      (is-true (nth-value 1 (warnings-from
                             (lambda ()
                               (apply #'run-command-as wm moving
                                      (sublis (list (cons :x (called wm :x))
                                                    (cons :pins (pinned-context wm)))
                                              call)))))
               "fixture: ~A: x did not move" label)
      (is (eq kept-p (and (seat-pending previewing) t)) "~A: the gesture" label)
      (is (eq (if kept-p '*test-release-keymap* '*root-keymap*) (seat-keymap previewing))
          "~A: the mode" label)
      (is (eq (called wm keyboard) (keyboard-focus previewing wm)) "~A: the keyboard" label))))

(test moving-a-previewed-window-to-another-cell-ends-the-gesture
  ;; the keyboard goes back to the committed focus, or with the window that the seat
  ;; itself takes out of the pins
  (dolist (same-seat-p '(t nil))
    (loop for (call . places) in '(((pin) :tile :float)
                                   ((pin-window) :tile :float)
                                   ((move-window :x :pins) :float))
          do (dolist (place places)
               (dolist (hidden '(() (:pinned)))
                 (is-gesture-after-moving nil :x call (list place) hidden
                                          :same-seat-p same-seat-p))))
    (dolist (call '((unpin) (move-window) (toggle-floating)))
      (is-gesture-after-moving nil :x call '(:pin) '()
                               :same-seat-p same-seat-p
                               :keyboard (if same-seat-p :x :a)))))

(test moving-another-window-keeps-the-gesture
  ;; Every row holds today. A command without a window acts on the previewed one, so
  ;; only another seat runs it here.
  (loop for (call place . hidden-tiers) in '(((pin-window :x) :tile () (:pinned))
                                             ((pin-window :x) :float () (:pinned))
                                             ((move-window :x :pins) :float () (:pinned))
                                             ((move-window :x) :pin ())
                                             ((pin) :tile () (:pinned))
                                             ((unpin) :pin ()))
        do (dolist (hidden hidden-tiers)
             (dolist (same-seat-p (if (rest call) '(t nil) '(nil)))
               (is-gesture-after-moving t :a call (list place) hidden
                                        :same-seat-p same-seat-p)))))

(test unpinning-from-hidden-pins-keeps-the-preview-of-the-same-windows-tile
  ;; holds today: the previewed tile stays where it was
  (dolist (same-seat-p '(t nil))
    (is-gesture-after-moving t :x '(unpin) '(:tile :pin) '(:pinned)
                             :same-seat-p same-seat-p :keyboard :x)))

(test a-group-moved-into-the-current-context-is-shown-with-the-keyboard-on-it
  ;; each row: the tiles of the current context, whose floats are hidden; its floats, before
  ;; and after; the keyboard is on a, a float or a tile there.
  (loop for (tree before floats) in '(((share-h () :x) () (((share-h () :a :b))))
                                      ((share-h () :x :a) () ((:b)))
                                      ((share-h () :x :a) (:b) ((:b)))
                                      ((share-h () :x :a :b) () ()))
        for wm = (seated-wm '(((:base :x) (:pins :b :a))) :tree tree :floats before
                            :pins '((share-h () :a :b)))
        do (setf (pad-shown-p wm) nil
                 (tier-shown-p :floats wm) nil)
           (select-up wm 1)
           (is (null (command-warnings wm #'move-to-context 1)) "~S, ~S: warned" tree before)
           (is (equal floats (named-by-proxy (wm-windows wm)
                                             (floating-form (presented-cell wm))))
               "~S, ~S: floats" tree before)
           (is (null (cell-floating (pinned-cell wm))) "~S, ~S: still pinned" tree before)
           (is (eq (and floats t) (tier-shown-p :floats wm)) "~S, ~S: shown" tree before)
           (is (equal (list (called wm :a) (presented-cell wm))
                      (multiple-value-list (keyboard-focus (wm-seat wm) wm)))
               "~S, ~S: keyboard" tree before)))

;;; Sending a selection into the pins, and unpin of a group (SL-045 PHASE-04). Windows are
;;; SEATED-WM's. The helpers of t/floating-containers.lisp serve the floating containers.

(defun hiding-pins (wm)
  "WM, whose pins are hidden."
  (setf (tier-shown-p :pinned wm) nil)
  wm)

(defun pin-wm (tree &rest seated-wm-options)
  "A SEATED-WM of SEATED-WM-OPTIONS tiling TREE, whose pins are hidden. The keyboard of its
one seat is on a, unless the :HISTORY option, a history of that seat, says otherwise."
  (hiding-pins (apply #'seated-wm (list (getf seated-wm-options :history '((:base :a))))
                      :tree tree
                      (alexandria:remove-from-plist seated-wm-options :history))))

(defun without-area (wm)
  "WM, whose one output has no area, so that no box can be made."
  (setf (wm-outputs wm) (list (sized-output 0 0))
        (monitor-output (focused-monitor wm)) nil)
  wm)

(defun selected-names (wm)
  "The names of the windows WM's first seat has selected."
  (mapcar #'window-proxy (run-command wm #'orrery.commands::selected-run-windows)))

(defun select-tiles (wm how)
  "Select, with the keyboard on the first of the tiles, the container above it
\(:CONTAINER), or a run of HOW tiles."
  (if (eq how :container)
      (select-up wm 1)
      (dotimes (step (1- how) wm)
        (run-command (if (zerop step) (started wm) wm) #'span-forward))))

(defun is-refused-whole (wm message thunk label)
  "Check that THUNK, which acts on WM, answers NIL and says MESSAGE alone, and changes no cell,
history, seat, selection or hidden tier."
  (flet ((state ()
           (list (stored-state wm) (context-state wm) (seat-selection (wm-seat wm))
                 (tier-shown-p :pinned wm) (tier-shown-p :floats wm))))
    (let ((before (state)))
      (multiple-value-bind (warnings answer) (warnings-from thunk)
        (is (equal (list message) warnings) "~A: said ~S" label warnings)
        (is (null answer) "~A: answered ~S" label answer))
      (is-true (equal before (state)) "~A: changed something" label))))

(defun pinned-answer (wm)
  "The warnings and the answer of PIN on WM."
  (warnings-from (lambda () (run-command wm #'pin))))

(test pin-takes-the-selection-as-one-float
  (loop for (label tree how selected float left) in *tiled-selections*
        for wm = (pin-wm tree)
        for twin = (pin-wm tree)
        do (select-tiles wm how)
           (select-tiles twin how)
           (is (equal selected (selected-names wm)) "fixture: ~A" label)
           (run-command twin #'toggle-floating)
           (multiple-value-bind (warnings answer) (pinned-answer wm)
             (is (null warnings) "~A: said ~S" label warnings)
             (is (eq :moved answer) "~A: answered ~S" label answer))
           (is (equal (list (list float)) (floated-in wm :pins)) "~A: pinned" label)
           (is (equal (floated-in twin :base) (floated-in wm :pins)) "~A: rule" label)
           (is (equal left (proxy-form wm)) "~A: left" label)
           (is (null (floated-in wm :base)) "~A: floats" label)
           (is-true (floating-box-form twin (current-context twin) (called twin :a))
                    "fixture: ~A: no box" label)
           (is (equal (floating-box-form twin (current-context twin) (called twin :a))
                      (floating-box-form wm (pinned-context wm) (called wm :a)))
               "~A: box" label)
           (is-true (tier-shown-p :pinned wm) "~A: pins" label))
  ;; A floating container goes in the box it has.
  (dolist (how '(:container :run))
    (let ((wm (hiding-pins (group-command-wm))))
      (select-group wm how)
      (multiple-value-bind (warnings answer) (pinned-answer wm)
        (is (null warnings) "~S: said ~S" how warnings)
        (is (eq :moved answer) "~S: answered ~S" how answer))
      (is (equal '(((share-h () (:a 2) :b))) (floated-in wm :pins)) "~S: pinned" how)
      (is (null (floated-in wm :base)) "~S: floats" how)
      (is (equal *travel-box* (floating-box-form wm (pinned-context wm) (called wm :b)))
          "~S: box" how)
      (is-true (tier-shown-p :pinned wm) "~S: pins" how)))
  ;; So does one in a pad.
  (let ((wm (hiding-pins (seated-wm '(((:base :x) (:pad :b :a))) :tree '(share-h () :x)
                                    :pads '((share-h () :a :b))))))
    (select-group wm :container)
    (is (equal '(() :moved) (multiple-value-list (pinned-answer wm))))
    (is (equal '(((share-h () :a :b))) (floated-in wm :pins)))
    (is (null (floated-in wm :pad))))
  ;; What the pins hold keeps its place there, and the rest arrive as one.
  (loop for (label wm select) in `(("a run" ,(pin-wm '(share-h () :a :b :c) :pins '(:b))
                                            ,(lambda (wm) (select-tiles wm 3)))
                                   ("a floating container"
                                    ,(hiding-pins (group-command-wm
                                                   :float '(share-h () :a :b :c) :pins '(:b)))
                                    ,(lambda (wm) (select-group wm :container))))
        do (funcall select wm)
           (is (equal '(() :moved) (multiple-value-list (pinned-answer wm))) "~A" label)
           (is (equal '((:b) ((share-h () :a :c))) (floated-in wm :pins)) "~A: pinned" label)
           (is (null (floated-in wm :base)) "~A: floats" label))
  ;; What is pinned already stays so, and the pins are in view.
  (let ((wm (seated-wm '(((:pins :b :a))) :tree '(share-h () :x)
                       :pins '((share-h () :a :b)))))
    (select-group wm :container)
    (let ((before (stored-state wm)))
      (multiple-value-bind (warnings answer) (pinned-answer wm)
        (is (null warnings))
        (is (eq :unchanged answer)))
      (is-true (equal before (stored-state wm)))
      (is-true (tier-shown-p :pinned wm))))
  ;; PIN-WINDOW takes one window, from the tiles or from a group, and shows nothing.
  (loop for (label wm) in `(("a tile" ,(pin-wm '(share-h () :a :b)))
                            ("a window of a group" ,(hiding-pins (group-command-wm))))
        do (is (eq :moved (run-command wm #'pin-window)) "~A: not pinned" label)
           (is (equal (list (pinned-context wm)) (window-contexts wm (called wm :a)))
               "~A: not in the pins alone" label)
           (is-false (tier-shown-p :pinned wm) "~A: pins shown" label)))

(test pin-opens-a-minimised-window-of-the-group
  (let ((wm (pin-wm '(share-h () (share-v () :a (:minimised :b)) :x))))
    (select-up wm 1)
    (is (equal '(:b) (suppressed-names (presented-cell wm))) "fixture: b is not minimised")
    (multiple-value-bind (warnings answer) (pinned-answer wm)
      (is (null warnings))
      (is (eq :moved answer)))
    (is (equal '(((share-v () :a :b))) (floated-in wm :pins)))
    (is (null (suppressed-names (pinned-cell wm))))
    (is (equal '(share-h () :x) (proxy-form wm)))))

(test pin-of-a-root-does-nothing
  (let ((wm (pin-wm '(share-h () :a :b :x))))
    (select-up wm 3)
    (is (eq (cell-tree (presented-cell wm))
            (first (run-command wm #'orrery.commands::selected-run)))
        "fixture: the root is not selected")
    (let ((before (list (stored-state wm) (context-state wm))))
      (multiple-value-bind (warnings answer) (pinned-answer wm)
        (is (null warnings))
        (is (null answer)))
      (is-true (equal before (list (stored-state wm) (context-state wm)))))
    (is-false (tier-shown-p :pinned wm))))

(defun window-refusal (wm name which)
  "The text of the refusal that names the window NAME of WM: WHICH :SEND or :FLOAT."
  (format nil (ecase which
                (:send "orrery: window ~A cannot be sent now; nothing moved.")
                (:float "orrery: window ~A could not be floated; nothing moved."))
          (window-id (called wm name))))

(test pin-refuses-a-selection-whole
  (flet ((refused (label wm message &optional (thunk (lambda () (run-command wm #'pin))))
           (is-refused-whole wm message thunk label)))
    ;; one of three is closed; and the pins hold all three, so that only this applies
    (dolist (pins '(() (:a :b :c)))
      (let ((wm (pin-wm '(share-h () :a :b :c :x) :pins pins)))
        (select-tiles wm 3)
        (setf (window-closed-p (called wm :b)) t)
        (refused (format nil "a closed window, pins ~S" pins) wm (window-refusal wm :b :send))))
    (let ((wm (without-area (pin-wm '(share-h () :a :b)))))
      (refused "a tile with no box" wm (window-refusal wm :a :float)))
    (let ((wm (without-area (hiding-pins (group-command-wm)))))
      (refused "a window leaving a group with no box" wm (window-refusal wm :a :float)))
    (let ((wm (pin-wm '(share-h () :a :b))))
      (mark-minimised wm :base :a)
      (refused "a minimised window that has the keyboard" wm (window-refusal wm :a :float)
               (lambda () (run-command wm #'pin-window (called wm :a)))))
    (loop for (item . names) in '(((:minimised :b) :b)
                                  ((share-v () (:minimised :b) (:minimised :c)) :b :c))
          do (let ((wm (pin-wm `(share-h () :a ,item :x))))
               (select-tiles wm 2)
               (is (equal (cons :a names) (selected-names wm)) "fixture: ~S" item)
               (refused (format nil "a run with ~S" item) wm
                        "orrery: a minimised item cannot float; nothing moved.")))
    (dolist (how '(2 :container))
      (let ((wm (without-area (pin-wm '(share-h () (share-v () :a :b) :c :x)))))
        (select-tiles wm how)
        (refused (format nil "~S with no box" how) wm
                 "orrery: the selection could not be floated; nothing moved.")))
    ;; part of a float, which the pins hold none or some of
    (loop for (float how) in *float-parts*
          do (dolist (pins '(() (:a)))
               (let ((wm (hiding-pins (group-command-wm :float float :pins pins))))
                 (select-part wm how)
                 (refused (format nil "part of ~S, pins ~S" float pins) wm
                          (concatenate 'string "orrery: only a whole floating container, "
                                       "or one window of it, can change context; "
                                       "nothing moved.")))))))

(test a-window-with-no-box-to-leave-a-group-in-makes-no-pad
  (let ((wm (without-area (group-command-wm))))
    (is-refused-whole wm (window-refusal wm :a :float)
                      (lambda () (run-command wm #'send-to-pad "new")) "a new pad")
    (is (null (find-context wm "new")))))

(test pin-only-detaches-what-the-pins-hold
  ;; Every window is pinned, so none arrives and no box is needed. b is minimised in the pins.
  (flet ((detached (label wm)
           (without-area wm)
           (mark-minimised wm :pins :b)
           (multiple-value-bind (warnings answer) (pinned-answer wm)
             (is (null warnings) "~A: said ~S" label warnings)
             (is (eq :detached answer) "~A: answered ~S" label answer))
           (is-true (tier-shown-p :pinned wm) "~A: pins" label)
           (is (null (suppressed-names (pinned-cell wm))) "~A: b is minimised" label)
           (dolist (name '(:a :b))
             (is (equal (list (pinned-context wm)) (window-contexts wm (called wm name)))
                 "~A: ~S is not in the pins alone" label name))))
    (loop for (label tree how selected nil left) in *tiled-selections*
          for wm = (pin-wm tree :pins selected)
          do (select-tiles wm how)
             (is (equal selected (selected-names wm)) "fixture: ~A" label)
             (detached label wm)
             (is (equal left (proxy-form wm)) "~A: left" label))
    (let ((wm (hiding-pins (group-command-wm :float '(share-h () :a :b) :pins '(:a :b)))))
      (select-group wm :container)
      (detached "a whole float" wm)
      (is (null (floated-in wm :base)) "a whole float: left"))
    (loop for (float how rest) in *float-parts*
          for wm = (hiding-pins (group-command-wm :float float :pins '(:a :b)))
          do (select-part wm how)
             (detached (format nil "part of ~S" float) wm)
             (is (equal rest (floated-in wm :base)) "~S: what is left" float)
             (when rest
               (is (equal *travel-box* (floating-box-form wm (current-context wm)
                                                             (called wm :c)))
                   "~S: c is not a plain float in the box" float))))
  ;; One window, tiled and in a group, needs no box either.
  (dolist (wm (list (pin-wm '(share-h () :a :x) :pins '(:a))
                    (hiding-pins (group-command-wm :pins '(:a)))))
    (without-area wm)
    (is (equal '(() :detached) (multiple-value-list (pinned-answer wm))))
    (is (equal (list (pinned-context wm)) (window-contexts wm (called wm :a))))))

(defun unpin-wm (group &rest seated-wm-options)
  "A SEATED-WM whose pins float GROUP, a literal over the windows a, b and c. The
keyboard of its one seat is on a there, and the current context's floats and the pad are
hidden. SEATED-WM-OPTIONS are the base's :TREE and :FLOATS."
  (let ((wm (apply #'seated-wm '(((:base :x) (:pins :b :a))) :pins (list group)
                   seated-wm-options)))
    (setf (pad-shown-p wm) nil
          (tier-shown-p :floats wm) nil)
    wm))

(defun keyboard-on-p (wm name cell)
  "True when WM's first seat has its keyboard on the window NAME in CELL."
  (equal (list (called wm name) cell)
         (multiple-value-list (keyboard-focus (wm-seat wm) wm))))

(defun unpinned-answer (wm)
  "The warnings and the answer of UNPIN on WM."
  (warnings-from (lambda () (run-command wm #'unpin))))

(test unpin-brings-a-group-into-view-with-the-keyboard-on-it
  (dolist (how '(:container :run))
    (let* ((wm (unpin-wm '(share-h () (:a 2) :b) :tree '(share-h () :x)))
           (box (floating-box-form wm (pinned-context wm) (called wm :b))))
      (select-group wm how)
      (is-true box "fixture: no box")
      (is-false (tier-shown-p :floats wm) "fixture: floats shown")
      (is (eq :moved (nth-value 1 (unpinned-answer wm))) "~S: not moved" how)
      (is (equal '(((share-h () (:a 2) :b))) (floated-in wm :base)) "~S: floats" how)
      (is (null (floated-in wm :pins)) "~S: still pinned" how)
      (is (equal box (floating-box-form wm (current-context wm) (called wm :b)))
          "~S: box" how)
      (is-true (tier-shown-p :floats wm) "~S: floats hidden" how)
      (is (keyboard-on-p wm :a (presented-cell wm)) "~S: keyboard" how))))

(test unpin-shows-the-floats-only-when-one-is-there
  ;; each row: the tiles of the current context; its floats before and after; the keyboard
  ;; is on a in the pins, and then on a tile or a float of the current context.
  (loop for (tree before floats) in '(((share-h () :x) () (((share-h () :a :b))))
                                      ((share-h () :x :a) () ((:b)))
                                      ((share-h () :x :a) (:b) ((:b)))
                                      ((share-h () :x :a :b) () ()))
        for wm = (unpin-wm '(share-h () :a :b) :tree tree :floats before)
        do (select-group wm :container)
           (is-false (tier-shown-p :floats wm) "fixture: ~S: floats shown" tree)
           (unpinned-answer wm)
           (is (equal floats (floated-in wm :base)) "~S, ~S: floats" tree before)
           (is (null (floated-in wm :pins)) "~S, ~S: still pinned" tree before)
           (is (eq (and floats t) (tier-shown-p :floats wm)) "~S, ~S: shown" tree before)
           (is (keyboard-on-p wm :a (presented-cell wm)) "~S, ~S: keyboard" tree before)))

(test unpin-names-what-arrived
  ;; each row: the group in the pins; the tiles of the current context; what is selected, a
  ;; window or the container; what unpin says, given the WM, and what it answers.
  (flet ((container (wm count)
           (let ((arrived (first (last (cell-floating (presented-cell wm))))))
             (format nil "unpin: moved container ~A (~D windows) into the current context."
                     (and arrived (container-p (child-item arrived))
                          (container-id (child-item arrived)))
                     count)))
         (window (wm name)
           (format nil "unpin: moved window ~A into the current context."
                   (window-id (called wm name)))))
    (loop for (label group tree how says answer)
            in `(("all arrived" (share-h () :a :b :c) (share-h () :x) :container
                  ,(lambda (wm) (container wm 3)) :moved)
                 ("two of three arrived" (share-h () :a :b :c) (share-h () :x :a) :container
                  ,(lambda (wm) (container wm 2)) :moved)
                 ("one of two arrived" (share-h () :a :b) (share-h () :x :a) :container
                  ,(lambda (wm) (window wm :b)) :moved)
                 ("one window of a group" (share-h () :a :b) (share-h () :x) :window
                  ,(lambda (wm) (window wm :a)) :moved)
                 ("all held" (share-h () :a :b :c) (share-h () :x :a :b :c) :container
                  ,(constantly (concatenate 'string
                                            "unpin: the current context already held the 3 "
                                            "windows; only unpinned them."))
                  :detached))
          for wm = (unpin-wm group :tree tree)
          do (unless (eq how :window)
               (select-group wm how))
             (multiple-value-bind (warnings result) (unpinned-answer wm)
               (is (equal (list (funcall says wm)) warnings) "~A: said ~S" label warnings)
               (is (eq answer result) "~A: answered ~S" label result)))))

(test unpin-refuses-a-wider-selection-that-is-not-pinned
  (flet ((refused (label wm)
           (is-refused-whole wm "orrery: the selection is not pinned; nothing moved."
                             (lambda () (run-command wm #'unpin)) label)))
    ;; the pins hold another window, or one or all of those selected in the base
    (dolist (pins '((:y) (:a) ((share-h () :a :b))))
      (dolist (how '(2 :container))
        (let ((wm (pin-wm '(share-h () (share-v () :a :b) :c :x) :pins pins)))
          (setf (tier-shown-p :floats wm) nil)
          (select-tiles wm how)
          (is (equal '(:a :b) (selected-names wm)) "fixture: ~S" how)
          (refused (format nil "tiles, ~S, pins ~S" how pins) wm)))
      (let ((wm (hiding-pins (group-command-wm :pins pins))))
        (select-group wm :container)
        (refused (format nil "a floating container, pins ~S" pins) wm)))))

;;; A float of a context another display holds

(defun held-floats-wm ()
  "A TWO-DISPLAY-WM whose DP-2 holds \"other\", and both contexts' floats hidden:
\(values wm seat other current other-dp-2-cell)."
  (multiple-value-bind (wm seat) (two-display-wm :contexts '((:name "other")))
    (let ((other (find-context wm "other"))
          (current (current-context wm)))
      (setf (monitor-held-context (monitor-on wm "DP-2")) other
            (context-floats-shown-p other) nil
            (context-floats-shown-p current) nil)
      (values wm seat other current (cell-of wm other "DP-2")))))

(test a-dialog-shows-the-hidden-floats-of-the-context-another-display-holds
  (multiple-value-bind (wm seat other current held) (held-floats-wm)
    (let ((parent (adopted-window :p :p-node))
          (dialog (adopted-window :d :d-node 100 50)))
      (register-also wm parent dialog)
      (tile-last held parent)
      (setf (window-parent dialog) parent)
      (orrery.wm::open-dialog wm seat dialog (orrery.wm::landing-cell wm current))
      (is-true (context-floats-shown-p other) "the held context's floats are hidden")
      (is (not (context-floats-shown-p current))
          "the current context's floats were shown"))))

(test focus-window-shows-the-floats-of-the-cell-that-floats-the-window
  (multiple-value-bind (wm seat other current held) (held-floats-wm)
    (declare (ignore seat current))
    (let ((window (identified-window "f")))
      (register-also wm window)
      (add-floats held (floats-in-box window))
      (run-command wm #'focus-window window other)
      (is-true (context-floats-shown-p other)))))

(test a-dialog-of-a-context-no-display-shows-leaves-its-floats-hidden
  (multiple-value-bind (wm seat other current) (held-floats-wm)
    (let ((dialog (adopted-window :d :d-node 100 50)))
      (register-also wm dialog)
      (setf (monitor-held-context (monitor-on wm "DP-2")) nil)
      (orrery.wm::open-dialog wm seat dialog (orrery.wm::landing-cell wm other))
      (is (not (context-floats-shown-p other)) "its floats were shown")
      (is (not (context-floats-shown-p current))))))

;;; Pins on two displays

(defun pinned-here-wm ()
  "A TWO-DISPLAY-WM whose window :F floats in the pins of DP-1 and :G in those of DP-2,
with the keyboard on :A on DP-1: (values WM SEAT NEAR FAR A F G)."
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (destructuring-bind (f g) (adopted-windows :f :g)
      (register-also wm f g)
      (add-floats (cell-of wm (pinned-context wm) "DP-1") (floats-in-box f))
      (add-floats (cell-of wm (pinned-context wm) "DP-2") (floats-in-box g))
      (focus-in-order seat near (list a) wm)
      (values wm seat near far a f g))))

(test a-window-pinned-again-on-the-other-display-is-pinned-there-alone
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (let ((pins (pinned-context wm)))
        (tile-last far a)
        (focus-in-order seat near (list a) wm)
        (command-warnings wm #'pin)
        (is (equal '("DP-1") (holds-on wm pins a)))
        (is (equal '("DP-2") (holds-on wm (current-context wm) a)))
        (focus-in-order seat far (list a) wm)
        (command-warnings wm #'pin)
        (is (equal '("DP-2") (holds-on wm pins a)))))))

(test a-paste-into-the-pins-takes-a-window-out-of-the-pins-of-the-other-display
  (with-manage-config
    (multiple-value-bind (wm seat near far a f g) (pinned-here-wm)
      (declare (ignore near far a g))
      (destructuring-bind (h i) (adopted-windows :h :i)
        (let ((cell (cell-of wm (pinned-context wm) "DP-2")))
          (register-also wm h i)
          (add-floats cell (list (list (list 'share-h nil h i) '(10 10 50 50))))
          (focus-in-order seat cell (list h) wm))
        (setf (wm-copied-windows wm) (list f))
        (command-warnings wm #'paste-windows)
        (is (equal '("DP-2") (holds-on wm (pinned-context wm) f)))))))

(test a-window-of-the-context-is-pasted-to-both-displays-and-attach-window-focuses-it
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (setf (wm-copied-windows wm) (list b))
      (command-warnings wm #'paste-windows)
      (is (equal '("DP-1" "DP-2") (holds-on wm (current-context wm) b)))
      (is (member a (tree-windows (cell-tree near)))))
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (focus-in-order seat near (list a) wm)
      (command-warnings wm #'attach-window b)
      (is (equal '("DP-2") (holds-on wm (current-context wm) b)))
      (is (eq far (nth-value 1 (keyboard-focus seat wm)))))))

(test the-pins-of-another-display-are-not-reached-and-hide-with-these
  (with-manage-config
    (multiple-value-bind (wm seat near far a f g) (pinned-here-wm)
      (declare (ignore far))
      (command-warnings wm #'toggle-pinned-focus)
      (is (eq f (keyboard-focus seat wm)))
      (command-warnings wm #'toggle-pinned-focus)
      (is (eq a (keyboard-focus seat wm)))
      (command-warnings wm #'focus-other-layer)
      (is (eq f (keyboard-focus seat wm)))
      (command-warnings wm #'focus-other-layer)
      (is (equal (list a near) (multiple-value-list (keyboard-focus seat wm))))
      (is-true (showing-cell g wm))
      (command-warnings wm #'hide-tier :pinned)
      (is (null (showing-cell f wm)))
      (is (null (showing-cell g wm))))))

(test a-pin-moved-to-the-context-the-other-display-shows-leaves-the-keyboard-here
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (let ((f (first (adopted-windows :f)))
            (pins (cell-of wm (pinned-context wm) "DP-1")))
        (register-also wm f)
        (add-floats pins (floats-in-box f))
        (hold wm (current-context wm) "DP-1")
        (hold wm "web" "DP-2")
        (focus-in-order seat near (list a) wm)
        (focus-in-order seat pins (list f) wm)
        (command-warnings wm #'move-to-context "web")
        (is (equal '("DP-2") (holds-on wm "web" f)))
        (is (equal (list a near) (multiple-value-list (keyboard-focus seat wm))))))))
