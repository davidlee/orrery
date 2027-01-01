;;;; Pads (SL-030): a pad is a named context outside the sequence, and the shown
;;;; pad is the one in the display's pad position. See design § Pads and the
;;;; shown pad, § The display.

(in-package #:orrery/tests)

(def-suite* pads :in :unit)

;;; Finding and making a pad

(test ensure-pad-finds-the-pad-by-its-name-and-makes-it-once
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (pad (ensure-pad "notes" wm)))
    (is (not (null pad)) "ensure-pad made no pad for a free name")
    (is (eq :pad (context-role pad)) "the context ensure-pad made is not a pad")
    (is (eq pad (find-context wm "notes")) "the pad's name names no context")
    (is (member pad (wm-overlays wm)) "the pad is not one of the WM's overlays")
    (is (eq pad (ensure-pad "notes" wm)) "ensure-pad made a second pad for one name")
    (is (= 1 (count-if (lambda (context) (equal "notes" (context-name context)))
                       (wm-overlays wm)))
        "the overlays hold more than one context named for the pad")
    (is (subsetp (list (pinned-context wm) pad) (wm-overlays wm))
        "the overlays do not hold the pinned context and the pad")
    (is (= 1 (count :pad (wm-overlays wm) :key #'context-role))
        "the overlays hold more than one context of role :pad")))

(test ensure-pad-refuses-a-name-no-pad-can-hold-and-leaves-no-pad-behind
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (overlays (wm-overlays wm)))
    (dolist (name (list 42 :notes nil ""))
      (multiple-value-bind (warnings pad)
          (warnings-from (lambda () (ensure-pad name wm)))
        (is (= 1 (length warnings))
            "ensure-pad ~S was refused without a word" name)
        (is (null pad) "ensure-pad ~S answered a pad" name)))
    (multiple-value-bind (warnings pad)
        (warnings-from (lambda () (ensure-pad "web" wm)))
      (is (= 1 (length warnings))
          "ensure-pad took a workspace's name without a refusal")
      (is (null pad) "ensure-pad took a workspace's name and answered a pad"))
    (is (equal overlays (wm-overlays wm))
        "a refused ensure-pad left a context behind in the overlays")
    (is (eq :sequence (context-role (find-context wm "web")))
        "the workspace's name names a context outside the sequence")))

(test a-pads-layers-are-its-floats-and-its-cell-is-an-overlay-cell
  (let* ((wm (make-pinned-wm))
         (pad (ensure-pad "notes" wm))
         (cell (cell-of wm pad)))
    (is (equal '(:floating) (context-layers pad)) "a pad draws more than its floats")
    (is (equal '(:floating) (cell-layers wm cell)) "a pad's cell draws more than its floats")
    (is-true (overlay-cell-p wm cell) "a pad's cell is not an overlay cell")
    (is (not (sequence-context-p wm pad)) "the pad is in the WM's sequence")))

(test an-empty-pad-survives-tidy-contexts
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (pad (ensure-pad "notes" wm)))
    (is (null (cell-windows (cell-of wm pad))) "fixture: the pad holds a window")
    (tidy-contexts wm)
    (tidy-contexts wm)
    (is (eq pad (find-context wm "notes")) "the tidy collected the empty pad")
    (is (member pad (wm-overlays wm)) "the tidy removed the pad from the overlays")))

(test name-context-refuses-to-unname-a-pad-and-a-name-another-context-holds
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (pad (ensure-pad "notes" wm))
         (web (find-context wm "web")))
    (multiple-value-bind (warnings result)
        (warnings-from (lambda () (name-context wm pad nil)))
      (is (= 1 (length warnings)) "un-naming a pad was not refused")
      (is (null result) "un-naming a pad answered a name"))
    (is (eq pad (find-context wm "notes")) "the pad lost its name to a refusal")
    (multiple-value-bind (warnings result)
        (warnings-from (lambda () (name-context wm pad "web")))
      (is (= 1 (length warnings)) "a pad took a workspace's name without a refusal")
      (is (null result) "a pad took a workspace's name and answered a name"))
    (is (eq pad (find-context wm "notes")) "the refused name changed the pad's name")
    (is (eq web (find-context wm "web")) "the workspace lost its name to the pad")))

;;; What a cell owns on a display with a pad (design § The display)

(test while-a-pad-is-shown-a-background-cell-does-not-own-a-window-the-pad-holds
  ;; A cell the display does not show is reckoned in the presented position with
  ;; the shown pad above it, so the pad wins the window both hold.
  (destructuring-bind (a b p) (adopted-windows :a :b :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil b)
                                                  :focus (list b) :name "web"))
                            :pinned '()
                            :pads (floats-in-box b p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (web (cell-of wm "web")))
      (is (not (eq web (presented-cell wm))) "fixture: the web cell is presented")
      (is (member b (owned-windows wm web))
          "fixture: the background cell does not own its own window")
      (summon-pad pad (first (wm-seats wm)) wm)
      (is (member b (owned-windows wm (cell-of wm pad)))
          "the shown pad does not own the window it holds")
      (is (not (member b (owned-windows wm web)))
          "a background cell owns a window the shown pad also holds")
      (setf (pad-shown-p wm) nil)
      (is (member b (owned-windows wm web))
          "a hidden pad still covers a background cell's window"))))

(test a-hidden-pad-owns-its-floats-above-the-current-context-and-the-pin
  ;; A pad's cell that is not shown is reckoned in the pad position, so a hidden
  ;; pad owns what it holds even when the presented cell and the pin hold it too.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned (floats-in-box a)
                            :pads (floats-in-box a)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad")))
      (is (null (shown-pad wm)) "fixture: the pad is shown")
      (is (member a (owned-windows wm (cell-of wm pad)))
          "a hidden pad does not own the window it holds")
      (is (member a (owned-windows wm (pinned-cell wm)))
          "the pin does not own the window a hidden pad also holds")
      (is (not (member a (owned-windows wm (presented-cell wm))))
          "the presented cell owns a window the pin covers"))))

;;; The pads query (IMP-208): what a picker offers as a pad to send to.

(test the-pads-query-lists-defined-pads-then-made-ones-with-whether-each-is-shown
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((*pads* '())
           (wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad")))
      (define-pad "term" :app-id "foot" :command "foot")
      (define-pad "pad" :app-id "p" :command "p")
      (ensure-pad "notes" wm)
      (summon-pad pad (first (wm-seats wm)) wm)
      (let ((items (served-items wm "pads")))
        (is (equal '("term" "pad" "notes")
                   (mapcar (lambda (item) (item-field item "name")) items))
            "not the defined pads in order, then the pads made without a definition")
        (destructuring-bind (term made notes) items
          (is (eq 'null (item-field term "id")) "a pad not made yet has an id")
          (is (equal (context-id pad) (item-field made "id")))
          (is (equal (list t t nil)
                     (mapcar (lambda (item) (item-field item "defined")) items)))
          (is (equal (list nil t nil)
                     (mapcar (lambda (item) (item-field item "shown")) items)))
          (is (equal (list (window-id p)) (array-list (item-field made "windows"))))
          (is (null (array-list (item-field notes "windows")))))))))

;;; The shown pad (design § The shown pad)

(test summon-pad-makes-the-pad-current-and-shown-and-answers-it
  (let* ((wm (make-pad-wm))
         (pad (find-context wm "pad"))
         (seat (first (wm-seats wm))))
    (is (null (current-pad-of wm)) "fixture: a fresh WM has a current pad")
    (is-false (pad-shown-p wm) "a pad is shown before any summon")
    (is (eq pad (summon-pad pad seat wm)) "summon-pad did not answer the pad")
    (is (eq pad (current-pad-of wm)) "the summoned pad is not the current pad")
    (is-true (pad-shown-flag-of wm) "the summoned pad is not marked shown")
    (is-true (pad-shown-p wm) "the summoned pad does not answer pad-shown-p")
    (is (eq pad (shown-pad wm)) "shown-pad is not the pad summoned")))

(test summon-pad-refuses-a-context-that-is-not-a-pad-and-changes-nothing
  ;; F-7: a monitor's current pad is NIL or a :PAD member of WM-OVERLAYS, so a workspace
  ;; and NIL are both refused before any field is written.
  (destructuring-bind (a p) (adopted-windows :a :p)
    (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
      (let ((base (current-context wm))
            (cell (cell-of wm pad))
            (summoner (summoner-of wm))
            (focus (multiple-value-list (keyboard-focus seat wm))))
        (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
        (is (equal (list seat p cell) summoner)
            "fixture: the summon recorded no summoner")
        (dolist (candidate (list base nil))
          (signals error (summon-pad candidate seat wm))
          (is (eq pad (current-pad-of wm))
              "a refused summon made ~S the current pad" candidate)
          (is-true (pad-shown-flag-of wm)
                   "a refused summon stopped showing the pad")
          (is (equal summoner (summoner-of wm))
              "a refused summon changed the recorded summoner")
          (is (equal focus (multiple-value-list (keyboard-focus seat wm)))
              "a refused summon moved the keyboard"))))))

(test setting-pad-shown-p-hides-the-current-pad-and-shows-it-again
  (let* ((wm (make-pad-wm))
         (pad (find-context wm "pad"))
         (seat (first (wm-seats wm))))
    (summon-pad pad seat wm)
    (setf (pad-shown-p wm) nil)
    (is-false (pad-shown-p wm) "a hidden pad is still shown")
    (is (null (shown-pad wm)) "a hidden pad is the shown pad")
    (is (eq pad (current-pad-of wm)) "hiding lost the current pad")
    (is-true (setf (pad-shown-p wm) t) "showing the current pad answered false")
    (is-true (pad-shown-p wm) "the pad is not shown after being shown again")
    (is (eq pad (shown-pad wm)) "shown-pad is not the pad shown again")))

(test setting-pad-shown-p-with-no-current-pad-is-refused-and-changes-nothing
  (let ((wm (make-pad-wm :pads '())))
    (multiple-value-bind (warnings result)
        (warnings-from (lambda () (setf (pad-shown-p wm) t)))
      (is (= 1 (length warnings)) "showing with no current pad was not refused")
      (is (null result) "showing with no current pad answered true"))
    (is (null (current-pad-of wm)) "a refused show made a pad current")
    (is-false (pad-shown-flag-of wm) "a refused show marked a pad shown")
    (is-false (pad-shown-p wm) "a refused show shows a pad")))

(test an-empty-pad-is-shown-even-under-a-fullscreen-window
  (with-zero-style
    (destructuring-bind (a) (adopted-windows :a)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '() :pads '() :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (seat (first (wm-seats wm))))
        (arranged wm)
        (summon-pad pad seat wm)
        (is-true (pad-shown-p wm) "an empty summoned pad is not shown")
        (is (eq pad (shown-pad wm)) "shown-pad is not the empty summoned pad")
        (mark-in-cell (presented-cell wm) a :fullscreen :on)
        (arranged wm)
        (is-true (pad-shown-p wm) "a fullscreen window below unshows the pad")
        (is (eq pad (shown-pad wm))
            "shown-pad is not the pad a fullscreen window covers")))))

;;; The departures: with-departures (design § Focus)

(test with-overlay-departures-hiding-a-pad-under-a-seats-focus-clears-the-pointer
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (base (presented-cell wm)))
      (summon-pad pad seat wm)
      (take-focus seat p wm)
      (is (eq (cell-of wm pad) (seat-stored-cell seat))
          "fixture: the shown pad did not take the keyboard")
      (setf (pad-shown-p wm) nil)
      (is (null (seat-stored-cell seat))
          "hiding the pad left the seat's pointer on its cell")
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq a window) "hiding the pad did not return the keyboard to the base")
        (is (eq base cell) "the keyboard is not in the base after the hide"))
      (setf (pad-shown-p wm) t)
      (is-true (pad-shown-p wm) "fixture: the pad is not shown again")
      (is (null (seat-stored-cell seat))
          "showing the pad again put the seat's pointer back on it")
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq a window) "showing the pad again took the keyboard back to it")
        (is (eq base cell) "showing the pad again moved the keyboard")))))

(test with-overlay-departures-replacing-a-pad-with-an-empty-one-falls-back-to-the-base
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (base (presented-cell wm)))
      (summon-pad pad seat wm)
      (take-focus seat p wm)
      (is (eq (cell-of wm pad) (seat-stored-cell seat))
          "fixture: the outgoing pad did not take the keyboard")
      (let ((incoming (ensure-pad "incoming" wm)))
        (is (null (cell-windows (cell-of wm incoming)))
            "fixture: the incoming pad holds a window")
        (summon-pad incoming seat wm)
        (is (eq incoming (shown-pad wm)) "fixture: the incoming pad is not shown")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "the seat did not fall back to the base")
          (is (eq base cell) "the keyboard is not in the base"))
        (is (null (seat-stored-cell seat))
            "replacing the pad left the seat's pointer on the outgoing one")))))

(test with-overlay-departures-a-preview-of-the-outgoing-pad-its-switch-is-discarded
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (focus-in-order seat cell (list p q))
      (start-switching seat cell)
      (is (eq cell (seat-stored-cell seat))
          "fixture: the shown pad does not have the keyboard")
      (is (equal (list q p) (switch-offerings seat))
          "fixture: the switch does not offer the outgoing pad's windows")
      (is (eq p (primary-focus wm))
          "fixture: the switch does not preview a window of the outgoing pad")
      (setf (pad-shown-p wm) nil)
      (is (null (seat-switch seat))
          "the outgoing pad's departure kept a preview of its own window"))))

(test with-overlay-departures-a-preview-of-a-pin-window-the-incoming-pad-takes-its-switch-is-discarded
  ;; F-1: a second seat summons, so the previewing seat's switch ends only if
  ;; the departure rule discards it, never because the summon's own focus
  ;; request ended the gesture. The same-seat assertions the one-seat version
  ;; made are kept below.
  ;; F-6: the same summon pins the order of the two steps: A's departure
  ;; settles before B's target is chosen, so B takes Q from the primary history
  ;; rather than the P A previewed, which the pad now shows.
  (destructuring-bind (p q r) (adopted-windows :p :q :r)
    (let* ((wm (make-pad-wm :pinned (floats-in-box p r)
                            :pads (floats-in-box p q)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (pinned (pinned-cell wm))
           (a (first (wm-seats wm)))
           (b (second (wm-seats wm))))
      ;; A remembers Q in the hidden pad, then previews P in the pin.
      (focus-in-order a cell (list q))
      (focus-in-order a pinned (list p r))
      (start-switching a pinned)
      (is (eq pinned (showing-cell p wm))
          "fixture: the previewed window is not shown in the pin")
      (is (eq p (primary-focus wm))
          "fixture: the switch does not preview a pin window")
      (is (null (seat-focus-history b cell wm))
          "fixture: the summoning seat remembers a pad float")
      (summon-pad pad b wm)
      (is (eq cell (showing-cell p wm))
          "fixture: the incoming pad does not show the previewed window")
      (is (member p (owned-windows wm cell))
          "the incoming pad does not own the previewed window")
      (is (null (seat-switch a))
          "the incoming pad kept a preview whose window changed cell")
      (multiple-value-bind (window where) (keyboard-focus b wm)
        (is (eq q window)
            "the summon focused the window the other seat previewed")
        (is (eq cell where)
            "the summon left the summoning seat's keyboard outside the pad"))
      (is (equal (list b q cell) (summoner-of wm))
          "the summon recorded another window or cell for the summoner"))))

(test with-overlay-departures-a-preview-whose-window-another-seat-sends-away-its-switch-is-discarded
  ;; The F-11 case: without the rule the switch's drop moves it on to Y, which
  ;; sits in the same base cell, so the seat previews a window it never chose.
  (destructuring-bind (a x y) (adopted-windows :a :x :y)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :floating (floats-in-box x y)
                            :pinned '() :pads '()
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (base (presented-cell wm))
           (source (current-context wm))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm))))
      (focus-in-order two base (list x y))
      (start-switching two base)
      (is (equal (list y x) (switch-offerings two))
          "fixture: the switch does not offer Y after X")
      (multiple-value-bind (window cell) (keyboard-focus two wm)
        (is (eq x window) "fixture: the second seat does not preview X")
        (is (eq base cell) "fixture: the preview is not in the base"))
      (is (eq :moved (move-window-to-cell wm one x (cell-of wm pad) (cell-of wm source)))
          "fixture: X did not move into the hidden pad")
      (is (null (seat-switch two))
          "the send moved the switch on to the next window instead of discarding it")
      (is (eq base (seat-stored-cell two))
          "the send took the second seat's pointer off the base"))))

(test with-overlay-departures-a-pin-window-the-summoned-pad-takes-clears-the-pointer
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned (floats-in-box p) :pads (floats-in-box p)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (pinned (pinned-cell wm))
           (seat (first (wm-seats wm)))
           (summoner (second (wm-seats wm)))
           (base (presented-cell wm)))
      (take-focus seat p wm)
      (is (eq pinned (seat-stored-cell seat))
          "fixture: the pin does not have the keyboard")
      ;; Another seat summons: the summon's own focus request is for it alone,
      ;; so SEAT sees only the departures.
      (summon-pad pad summoner wm)
      (is (member p (owned-windows wm (cell-of wm pad)))
          "fixture: the shown pad does not own the pin's window")
      (is (not (member p (owned-windows wm pinned)))
          "fixture: the pin still owns the window the pad took")
      (is (null (seat-stored-cell seat))
          "the pad took the pin's only window and the pointer stayed on the pin")
      (setf (pad-shown-p wm) nil)
      (is (null (seat-stored-cell seat))
          "hiding the pad left a pointer for the pin to snap back to")
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq a window) "hiding the pad snapped the keyboard back to the pin")
        (is (eq base cell) "the keyboard is not in the base after the hide")))))

(test with-overlay-departures-a-fullscreen-window-over-an-overlay-the-pointer-is-kept
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned (floats-in-box p) :pads '()
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (pinned (pinned-cell wm))
             (seat (wm-seat wm))
             (base (presented-cell wm)))
        (take-focus seat p wm)
        (mark-in-cell base a :fullscreen :on)
        (arranged wm)
        (is (eq :fullscreen (plan-zoom-of (cell-plan base) a))
            "fixture: the base window is not fullscreen")
        (summon-pad pad seat wm)
        (is-true (pad-shown-p wm) "fixture: the empty pad is not shown")
        (is (member p (owned-windows wm pinned))
            "fixture: the pin does not own the window it holds")
        (is (eq pinned (seat-stored-cell seat))
            "a fullscreen window over the overlay cleared the seat's pointer")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "the pin lost the keyboard behind the fullscreen window")
          (is (eq pinned cell) "the keyboard left the pinned cell"))))))

(test with-overlay-departures-an-unrelated-preview-is-kept
  (destructuring-bind (a x y p) (adopted-windows :a :x :y :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus '()
                            :floating (floats-in-box x y)
                            :pinned '() :pads (floats-in-box p)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (base (presented-cell wm))
           (seat (first (wm-seats wm)))
           (summoner (second (wm-seats wm))))
      (focus-in-order seat base (list x y))
      (start-switching seat base)
      (is (equal (list y x) (switch-offerings seat))
          "fixture: the switch does not offer the base windows")
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq x window) "fixture: the switch does not preview a base window")
        (is (eq base cell) "fixture: the preview is not in the base"))
      ;; Another seat summons: the summon's own focus request ends only its
      ;; gesture, so SEAT's preview sees only the departures.
      (summon-pad pad summoner wm)
      (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
      (is (equal (list y x) (switch-offerings seat))
          "summoning the pad lost or changed the preview's switch")
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq x window) "summoning the pad moved the preview off its window")
        (is (eq base cell) "summoning the pad moved the preview out of the base")))))

(test with-overlay-departures-a-gone-switch-is-discarded
  ;; The preview rule's first clause: the operation left no switch to keep.
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (focus-in-order seat cell (list p q))
      (start-switching seat cell)
      (is (eq '*test-release-keymap* (seat-keymap seat))
          "fixture: the switch is not a mode of the seat")
      (is (not (null (seat-switch seat))) "fixture: no switch is pending")
      (orrery.wm::with-departures (wm)
        (setf (orrery.wm::seat-gesture seat) nil))
      (is (null (seat-switch seat)) "fixture: the operation left no switch")
      (is (eq '*root-keymap* (seat-keymap seat))
          "a seat whose switch the operation left gone stayed in its mode"))))

(test with-overlay-departures-a-preview-no-cell-shows-switch-is-discarded
  ;; The preview's window resolves to no shown cell before the operation and
  ;; after it: a switch no cell can show is discarded, not kept in place.
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (is (null (shown-pad wm)) "fixture: the pad is shown")
      (focus-in-order seat cell (list p q))
      (start-switching seat cell)
      (is (eq '*test-release-keymap* (seat-keymap seat))
          "fixture: the switch is not a mode of the seat")
      (is (null (orrery.wm::pending-candidate seat wm))
          "fixture: the preview's window resolves to a shown cell")
      (let ((other (ensure-pad "other" wm)))
        (is (not (eq pad other)) "fixture: the second pad is the first")
        (summon-pad other seat wm)
        (is (eq other (shown-pad wm)) "fixture: the summoned pad is not shown")
        (is (null (showing-cell p wm))
            "fixture: the shown pad holds the previewed window")
        (is (null (seat-switch seat))
            "a pad operation kept a preview whose window no cell shows")
        (is (eq '*root-keymap* (seat-keymap seat))
            "a pad operation left the seat in a mode with no switch")))))

(test an-unchanged-or-refused-move-into-a-pad-leaves-focus-and-previews-alone
  ;; Both states are ones the departure rules would change: the pointer names a
  ;; cell the display does not show, and the preview resolves to no cell.
  (destructuring-bind (a p q) (adopted-windows :a :p :q)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p q)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm))))
      (is (null (shown-pad wm)) "fixture: the pad is shown")
      (focus-in-order one cell (list p q))
      (focus-in-order two cell (list p q))
      (start-switching two cell)
      (is (eq cell (seat-stored-cell one))
          "fixture: the first seat's pointer does not name the hidden pad")
      (is (not (member cell (shown-cells wm)))
          "fixture: the hidden pad's cell is shown")
      (let ((switch (seat-switch two)))
        (is (not (null switch)) "fixture: no switch started")
        (is (null (orrery.wm::pending-candidate two wm))
            "fixture: the preview's window resolves to a shown cell")
        (is (eq :unchanged (move-window-to-cell wm one q (cell-of wm pad) (cell-of wm pad)))
            "fixture: moving a window within the pad is not :unchanged")
        (is (eq switch (seat-switch two))
            "an unchanged move into a pad ended a pending switch")
        (is (eq cell (seat-stored-cell one))
            "an unchanged move into a pad cleared a seat's pointer")
        (multiple-value-bind (warnings result)
            (warnings-from
             (lambda () (move-window-to-cell wm one p (cell-of wm pad) (cell-of wm))))
          (is (= 1 (length warnings)) "fixture: the move was not refused")
          (is (null result) "fixture: the refused move answered a result"))
        (is (eq switch (seat-switch two))
            "a refused move into a pad ended a pending switch")
        (is (eq cell (seat-stored-cell one))
            "a refused move into a pad cleared a seat's pointer")))))

(test moving-a-window-into-a-pad-changes-neither-pad-field
  ;; DEC-282: sending a window to a pad, shown or not, changes neither which pad
  ;; is current nor whether it is shown.
  (destructuring-bind (f g) (adopted-windows :f :g)
    (let* ((wm (make-pad-wm :pads '() :floating (floats-in-box f g)))
           (pad (find-context wm "pad"))
           (seat (first (wm-seats wm)))
           (base (current-context wm)))
      (is (eq :moved (move-window-to-cell wm seat f (cell-of wm pad) (cell-of wm base)))
          "fixture: the float did not move into the hidden pad")
      (is (null (current-pad-of wm)) "a move into a hidden pad made it current")
      (is-false (pad-shown-flag-of wm) "a move into a hidden pad showed it")
      (summon-pad pad seat wm)
      (is (eq :moved (move-window-to-cell wm seat g (cell-of wm pad) (cell-of wm base)))
          "fixture: the float did not move into the shown pad")
      (is (eq pad (current-pad-of wm))
          "a move into the shown pad changed the current pad")
      (is-true (pad-shown-flag-of wm) "a move into the shown pad hid it"))))

;;; Summon focus (design § Focus)

;;; DEC-283: a summon focuses the summoning seat's most recently focused pad
;;; float, else the pad's front float, else nothing, and records the seat and
;;; where its keyboard then was in the monitor's summoner.

(test summon-focuses-the-most-recent-pad-float-in-the-summoning-seats-stored-history
  ;; The pad's front float, what the primary seat's history stacks on top, is Q;
  ;; the summoning seat focused P last, so P, not Q, takes the keyboard.
  (destructuring-bind (a p q) (adopted-windows :a :p :q)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p q)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm))))
      (focus-in-order one cell (list p q))
      (focus-in-order two cell (list q p))
      (take-focus two a wm)
      (is (eq a (keyboard-focus two wm))
          "fixture: the summoning seat is not in the base")
      (summon-pad pad two wm)
      (multiple-value-bind (window where) (keyboard-focus two wm)
        (is (eq p window)
            "the summon did not focus the summoning seat's most recent pad float")
        (is (eq cell where) "the summon left the keyboard outside the pad")))))

(test summon-focuses-the-stored-history-not-a-pending-preview
  ;; A switch's window is only previewed, so the summon reads the stored
  ;; history: P, focused last, takes the keyboard and the gesture ends.
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (focus-in-order seat cell (list q p))
      (start-switching seat cell)
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (eq q window) "fixture: the switch does not preview Q")
        (is (eq cell where) "fixture: the preview is not in the pad"))
      (summon-pad pad seat wm)
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (eq p window)
            "the summon focused the preview's window, not the stored history's")
        (is (eq cell where) "the summon left the keyboard outside the pad"))
      (is (null (seat-switch seat))
          "the summon left the seat's switch pending"))))

(test summon-focuses-the-front-float-when-the-seat-never-focused-a-pad-float
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '() :pads (floats-in-box p q)
                              :seats (list (make-seat :one) (make-seat :two))
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (cell (cell-of wm pad))
             (one (first (wm-seats wm)))
             (two (second (wm-seats wm))))
        ;; The primary seat's history is what the pad's plan stacks by, so it
        ;; decides the front float, Q; the summoning seat has focused no pad float.
        (focus-in-order one cell (list p q))
        (take-focus two a wm)
        (is (eq a (keyboard-focus two wm))
            "fixture: the summoning seat is not in the base")
        (summon-pad pad two wm)
        (multiple-value-bind (window where) (keyboard-focus two wm)
          (is (eq q window) "the summon did not focus the pad's front float")
          (is (eq cell where) "the summon left the keyboard outside the pad"))
        (arranged wm)
        (is (eq q (car (last (drawn-floats (shown-tier-plan wm cell :floating)))))
            "the float the summon focused is not the float drawn on top")))))

(test summon-focuses-the-front-float-in-stored-order-when-no-seat-focused-a-pad-float
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '() :pads (floats-in-box p q)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (cell (cell-of wm pad))
             (seat (wm-seat wm)))
        (is (eq a (primary-focus wm)) "fixture: the seat is not in the base")
        (summon-pad pad seat wm)
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq q window)
              "the summon did not focus the last float of the pad's stored order")
          (is (eq cell where) "the summon left the keyboard outside the pad"))
        (arranged wm)
        (is (eq q (car (last (drawn-floats (shown-tier-plan wm cell :floating)))))
            "the float the summon focused is not the float drawn on top")))))

(test summon-skips-a-stored-pad-float-river-closed-before-the-reap
  ;; F-3, DEC-283: the summon focuses a live float. River marks a window closed
  ;; at once, and the WM drains commands before the next reap, so P is still in
  ;; the pad's floating list when the summon runs.
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (focus-in-order seat cell (list q p))
      (is (eq p (first (seat-focus-history seat cell wm)))
          "fixture: the seat does not remember P most recently in the pad")
      (setf (window-closed-p p) t)
      (summon-pad pad seat wm)
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (eq q window) "the summon focused a float river already closed")
        (is (eq cell where) "the summon left the keyboard outside the pad"))
      (is (equal (list seat q cell) (summoner-of wm))
          "the summon recorded the closed float, not the live one"))))

(test summon-of-a-pad-whose-floats-are-all-closed-requests-nothing
  ;; F-3: the closed floats are no summon target, so the summon makes no focus
  ;; request: it neither ends the seat's preview nor moves the keyboard.
  (destructuring-bind (a x y p q) (adopted-windows :a :x :y :p :q)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus '()
                            :floating (floats-in-box x y)
                            :pinned '() :pads (floats-in-box p q)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (base (presented-cell wm))
           (seat (wm-seat wm)))
      (focus-in-order seat (cell-of wm pad) (list q p))
      (focus-in-order seat base (list x y))
      (start-switching seat base)
      (let ((switch (seat-switch seat))
            (history (seat-stored-history seat)))
        (is (equal (list y x) (switch-offerings seat))
            "fixture: the switch does not offer the base's floats")
        (is (eq x (primary-focus wm)) "fixture: the switch does not preview X")
        (setf (window-closed-p p) t
              (window-closed-p q) t)
        (summon-pad pad seat wm)
        (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
        (is (eq switch (seat-switch seat))
            "a summon with no live float ended the seat's preview")
        (is (eq history (seat-stored-history seat))
            "a summon with no live float wrote the seat's focus history")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq x window) "a summon with no live float moved the keyboard")
          (is (eq base where) "a summon with no live float moved its cell"))
        (is (equal (list seat x base) (summoner-of wm))
            "the summon recorded a keyboard it did not leave")))))

(test summon-of-an-empty-pad-requests-nothing-and-keeps-the-keyboard
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (base (presented-cell wm)))
      (is (null (cell-windows (cell-of wm pad))) "fixture: the pad holds a window")
      (let ((history (seat-stored-history seat)))
        (summon-pad pad seat wm)
        (is (eq history (seat-stored-history seat))
            "an empty pad's summon wrote the seat's focus history")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq a window) "an empty pad's summon moved the keyboard")
          (is (eq base where) "an empty pad's summon moved the keyboard's cell"))))))

(test summon-of-an-empty-pad-requests-nothing-and-falls-back-to-the-base
  ;; The seat is on the shown pad's float; the empty pad it summons takes the
  ;; pad down, so the keyboard returns to what the base focused.
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (other (ensure-pad "other" wm)))
      (summon-pad pad seat wm)
      (take-focus seat p wm)
      (is (eq p (primary-focus wm)) "fixture: the shown pad does not have the keyboard")
      (let ((history (seat-stored-history seat)))
        (summon-pad other seat wm)
        (is (eq other (shown-pad wm)) "fixture: the empty pad is not the shown pad")
        (is (eq history (seat-stored-history seat))
            "an empty pad's summon wrote the seat's focus history")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq a window) "the seat did not fall back to what the base focused")
          (is (eq base where) "the keyboard is not in the base cell"))))))

(test summon-focuses-again-after-the-seat-leaves-the-pad-for-the-base
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (is (eq p (primary-focus wm)) "the summon did not focus the pad's float")
      (click-focus seat a wm)
      (is (eq a (primary-focus wm)) "fixture: the seat did not leave the pad")
      (summon-pad pad seat wm)
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (eq p window)
            "summoning the shown pad again did not take the keyboard back to it")
        (is (eq cell where)
            "summoning the shown pad again left the keyboard in the base")))))

(test summon-focuses-only-the-summoning-seat
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm)))
           (base (presented-cell wm)))
      (is (eq a (primary-focus wm)) "fixture: the first seat is not in the base")
      (let ((history (seat-stored-history one)))
        (summon-pad pad two wm)
        (multiple-value-bind (window where) (keyboard-focus two wm)
          (is (eq p window) "the summon did not focus the summoning seat")
          (is (eq cell where)
              "the summon left the summoning seat's keyboard outside the pad"))
        (multiple-value-bind (window where) (keyboard-focus one wm)
          (is (eq a window) "the summon moved the first seat's keyboard")
          (is (eq base where) "the summon moved the first seat's keyboard's cell"))
        (is (eq history (seat-stored-history one))
            "the summon wrote the first seat's focus history")))))

(test pad-summoner-records-the-seat-and-where-the-summon-left-its-keyboard
  (destructuring-bind (p) (adopted-windows :p)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm)))
      (is (null (summoner-of wm))
          "fixture: a WM with no summon records a summoner")
      (summon-pad pad seat wm)
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (equal (list seat window where)
                   (summoner-of wm))
            "the summon did not record the seat and where its keyboard was")))))

(test pad-summoner-records-the-keyboard-an-empty-pads-summon-left
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (base (presented-cell wm)))
      (summon-pad pad seat wm)
      (is (equal (list seat a base) (summoner-of wm))
          "an empty pad's summon did not record the keyboard where it stayed"))))

(test pad-summoner-is-replaced-by-the-next-summon
  ;; One field holds one summon: the next summon, another seat's, replaces it.
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pinned '() :pads (floats-in-box p)
                            :seats (list (make-seat :one) (make-seat :two))
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm)))
           (other (ensure-pad "other" wm)))
      (summon-pad pad one wm)
      (is (equal (list one p cell) (summoner-of wm))
          "fixture: the first summon recorded no summoner")
      (is (null (cell-windows (cell-of wm other)))
          "fixture: the second pad holds a window")
      (take-focus two a wm)
      (summon-pad other two wm)
      (multiple-value-bind (window where) (keyboard-focus two wm)
        (is (eq a window) "fixture: the second seat is not in the base")
        (is (equal (list two window where) (summoner-of wm))
            "the field is not the second seat's summon: the first is still there")))))

(test pad-summoner-is-nil-after-a-hide-and-stays-nil-when-shown-again
  (destructuring-bind (p) (adopted-windows :p)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (is-true (summoner-of wm)
               "fixture: the summon recorded no summoner")
      (setf (pad-shown-p wm) nil)
      (is (null (summoner-of wm))
          "hiding the pad kept a summon for a late window to take the keyboard by")
      (setf (pad-shown-p wm) t)
      (is (null (summoner-of wm))
          "showing the pad without a focus request revived the hidden summon"))))

(test pad-summoner-is-kept-by-a-show-while-the-pad-is-shown
  (destructuring-bind (p) (adopted-windows :p)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (let ((summoner (summoner-of wm)))
        (is-true summoner "fixture: the summon recorded no summoner")
        (setf (pad-shown-p wm) t)
        (is (equal summoner (summoner-of wm))
            "showing the pad while it is shown changed the recorded summon")))))

;;; A workspace switch keeps a pad's focus (DEC-253, design § Focus).

(test workspace-switch-keeps-a-pad-windows-focus
  (destructuring-bind (a b p) (adopted-windows :a :b :p)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil b)
                                                  :focus (list b) :name "web"))
                            :pinned '() :pads (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm)))
      (summon-pad pad seat wm)
      (take-focus seat p wm)
      (is (eq p (primary-focus wm)) "fixture: the pad does not have the keyboard")
      (switch-to-context wm (find-context wm "web"))
      (multiple-value-bind (window where) (keyboard-focus seat wm)
        (is (eq p window) "a workspace switch took the keyboard off the pad's window")
        (is (eq cell where) "a workspace switch moved the keyboard out of the pad")))))

(test workspace-switch-keeps-a-pad-windows-focus-when-the-arriving-context-holds-it
  (with-zero-style
    (destructuring-bind (b p) (adopted-windows :b :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil b) :focus (list b)
                              :contexts (list (list :tree (list 'share-h nil p)
                                                    :focus (list p) :name "web"))
                              :pinned '() :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (cell (cell-of wm pad))
             (seat (wm-seat wm))
             (web (cell-of wm "web")))
        (summon-pad pad seat wm)
        (take-focus seat p wm)
        (arranged wm)
        (switch-to-context wm (find-context wm "web"))
        (arranged wm)
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window) "the switch took the keyboard off the pad's window")
          (is (eq cell where) "the switch moved the keyboard out of the pad"))
        (is (not (member p (owned-windows wm web)))
            "the arriving context owns a window the shown pad draws")
        (let ((tiles (find-if (lambda (tier)
                                (and (eq web (tier-cell tier))
                                     (eq :tiled (tier-layer tier))))
                              (wm-tiers wm))))
          (is-true tiles "fixture: the arriving context draws no tiles")
          (is (null (plan-placement (tier-plan tiles) p))
              "the arriving context's tiles tier places a window the pad draws"))
        (is-true (plan-placement (shown-tier-plan wm cell :floating) p)
                 "the pad's tier does not place the window it draws")
        (let ((requests (rendered wm)))
          (is (= 1 (times-drawn requests p))
              "the window in the pad and in the arriving context was drawn ~D times"
              (times-drawn requests p)))))))

;;; Command helpers: pin becomes overlay (design § Command helpers: pin becomes
;;; overlay). A pad's cell is an overlay cell, as the pinned cell is, so
;;; TOGGLE-FLOATING on a pad window moves it into the current context, tiles it
;;; there and focuses it (DEC-278), and the attach, detach and move commands
;;; keep a pad's keyboard as they keep a pin's.

(test toggle-floating-on-a-shown-pads-float-tiles-it-in-the-current-context
  ;; EX-2: a pad shows no tree, so a tile in the pad would be invisible.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (let ((cell (presented-cell wm))
              (pad-cell (cell-of wm pad)))
          (is (eq p (nth-value 0 (keyboard-focus seat wm)))
              "fixture: the pad's float does not have the keyboard")
          (is (eq pad-cell (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (run-command wm #'toggle-floating)
          (is (not (cell-holds-window-p pad-cell p))
              "the toggled window still floats in the pad")
          (is (member p (tree-windows (cell-tree cell)))
              "the toggled window is not tiled in the current context")
          (is (not (floating-in-p wm (current-context wm) p))
              "the toggled window floats in the current context")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq p window) "the keyboard left the window that moved")
            (is (eq cell where)
                "the keyboard is not in the presented cell")))))))

(test toggle-floating-refuses-a-window-a-pad-and-the-pin-also-holds
  ;; F-14, EX-1: moving the pad's occurrence into the current context would
  ;; leave the pin holding the window above the base, so the new tile would not
  ;; be drawn and the keyboard would go to the pin. The toggle refuses, says
  ;; which overlay holds it, and changes nothing.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat)
          (base-pad-wm (list a) (list p) :pin (list p))
        ;; Arrange first: a render of a live plan states what is drawn.
        (arranged wm)
        (let* ((base (current-context wm))
               (pad-cell (cell-of wm pad))
               (drawn (rendered wm))
               (before (context-state wm)))
          (is (floating-in-p wm pad p) "fixture: the pad does not float the window")
          (is (floating-in-p wm (pinned-context wm) p)
              "fixture: the pin does not float the window")
          (is (eq pad-cell (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (is (= 1 (times-drawn drawn p))
              "fixture: the pad's float is not drawn once")
          (multiple-value-bind (warnings result)
              (warnings-from (lambda () (run-command wm #'toggle-floating)))
            (declare (ignore result))
            (is (= 1 (length warnings))
                "the toggle did not refuse once: ~S" warnings)
            (when warnings
              (is (search "the pinned context" (first warnings))
                  "the refusal does not name the overlay that holds it: ~S"
                  warnings)))
          (is (floating-in-p wm pad p)
              "the refusal took the window out of the pad")
          (is (floating-in-p wm (pinned-context wm) p)
              "the refusal took the window out of the pin")
          (is (not (cell-holds-window-p (cell-of wm base) p))
              "the refusal put the window in the current context")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq p window) "the refusal moved the keyboard off the window")
            (is (eq pad-cell where) "the refusal moved the keyboard out of the pad"))
          (is (equal drawn (rendered wm))
              "the refusal changed what is drawn")
          (is (equal before (context-state wm))
              "the refusal changed the WM"))))))

(test toggle-floating-of-a-shown-pads-float-closed-before-the-reap-changes-nothing
  ;; F-2: the move refuses a window river closed before the reap, and a refused
  ;; move must not take the focus either. TAKE-FOCUS after the COND would forget
  ;; the sent focus and send it again, though the keyboard is unchanged.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
            "fixture: the keyboard is not in the pad")
        (focus-sent wm)
        (is (eq p (orrery.wm::seat-sent-focus seat))
            "fixture: the focus pass did not record the sent focus")
        (setf (window-closed-p p) t)
        (let ((before (context-state wm))
              (sent (orrery.wm::seat-sent-focus seat))
              (history (seat-stored-history seat))
              (gesture (orrery.wm::seat-gesture seat)))
          (multiple-value-bind (warnings result)
              (warnings-from (lambda () (run-command wm #'toggle-floating)))
            (declare (ignore result))
            (is (= 1 (length warnings))
                "the toggle did not refuse once: ~S" warnings)
            (when warnings
              (is (search "not an adopted, open window" (first warnings))
                  "the refusal is not the move's: ~S" warnings)))
          (is (floating-in-p wm pad p)
              "the refusal took the closed window out of the pad")
          (is (equal before (context-state wm)) "the refusal changed the WM")
          (is (eq sent (orrery.wm::seat-sent-focus seat))
              "the refusal forgot the sent focus")
          (is (eq history (seat-stored-history seat))
              "the refusal wrote the seat's focus history")
          (is (eq gesture (orrery.wm::seat-gesture seat))
              "the refusal changed the seat's gesture")
          (is (null (focus-sent wm))
              "a focus send after the refusal sent the unchanged focus"))))))

(test attach-window-to-the-current-context-keeps-the-keyboard-on-the-pads-window
  ;; EX-4: the window now floats in the pad and tiles in the current context;
  ;; the pad tier draws it, so the keyboard goes back to it in the pad.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (is (eq p (keyboard-focus seat wm)) "fixture: the keyboard is not on the pad's window")
        (run-command wm #'attach-window)
        (is (member p (cell-windows (presented-cell wm)))
            "the window was not attached to the current context")
        (is (floating-in-p wm pad p) "the attached window left the pad")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window)
              "attaching the pad's window moved the keyboard off it")
          (is (eq (cell-of wm pad) where)
              "attaching the pad's window moved the keyboard out of the pad"))))))

(test attach-window-from-a-shown-pad-keeps-the-keyboard-in-the-pad
  ;; EX-4: attaching a pad's window to another context remembers it there; the
  ;; pad keeps the keyboard, as a pin does.
  (with-zero-style
    (destructuring-bind (a p b) (adopted-windows :a :p :b)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '()
                              :contexts (list (list :tree (list 'share-h nil b)
                                                    :name "web"))
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (web (find-context wm "web"))
             (seat (wm-seat wm)))
        (summon-pad pad seat wm)
        (take-focus seat p wm)
        (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
            "fixture: the keyboard is not in the pad")
        (run-command wm #'attach-window p web)
        (is (member p (cell-windows (cell-of wm web)))
            "the window was not attached to the other context")
        (is (floating-in-p wm pad p) "the attached window left the pad")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window)
              "attaching the pad's window moved the keyboard off it")
          (is (eq (cell-of wm pad) where)
              "attaching the pad's window moved the keyboard out of the pad"))))))

;;; Attaching a held window focuses it where focus-window puts it (SL-042
;;; PHASE-04, VT-2).

(test attaching-a-held-window-from-a-pad-keeps-the-keyboard-on-it
  ;; rejects: the old no-op keeping the keyboard on the pad when a base window was picked.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (let ((base (presented-cell wm)))
          (is (eq p (keyboard-focus seat wm))
              "fixture: the keyboard is not on the pad's window")
          (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (is (null (command-warnings wm #'attach-window a)))
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq a window)
                "attaching the held base window did not focus it")
            (is (eq base where)
                "attaching the held base window left the keyboard off the base")))))))

(test attaching-a-held-window-the-pin-shows-focuses-it-in-the-pin
  ;; rejects: focusing the base occurrence instead of the pin that draws it.
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list b)
                              :pinned (floats-in-box a)
                              :pads '()
                              :area '(0 0 100 100)))
             (base (current-context wm))
             (pinned (pinned-cell wm))
             (seat (wm-seat wm)))
        (is-true (tier-shown-p :pinned wm) "fixture: the pins are hidden")
        (is (eq b (keyboard-focus seat wm)) "fixture: the keyboard is not on b")
        (is (null (command-warnings wm #'attach-window a)))
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq a window)
              "attaching a held window the pin shows did not focus it there")
          (is (eq pinned where)
              "the keyboard is not in the pin's cell"))
        (is (eq base (current-context wm))
            "attaching a held window the pin shows switched context")))))

(test attaching-a-held-window-a-shown-pad-holds-focuses-the-pad
  ;; rejects: focusing the base occurrence when the shown pad draws the window above it.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a p) :focus (list a)
                              :pinned '()
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (pad-cell (cell-of wm pad))
             (base (current-context wm))
             (seat (wm-seat wm)))
        (summon-pad pad seat wm)
        (take-focus seat a wm)
        (is (eq a (keyboard-focus seat wm)) "fixture: keyboard not on a")
        (is (eq (presented-cell wm) (nth-value 1 (keyboard-focus seat wm)))
            "fixture: keyboard not in the base")
        (is (member p (cell-windows (presented-cell wm)))
            "fixture: the current context does not hold p")
        (is (null (command-warnings wm #'attach-window p)))
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window)
              "attaching a held window the pad shows did not focus it there")
          (is (eq pad-cell where)
              "the keyboard is not in the pad's cell"))
        (is (eq base (current-context wm))
            "attaching moved the current context")))))

(test move-window-of-a-pad-window-into-the-pin-leaves-the-keyboard-in-the-base
  ;; EX-4: the keyboard is the base's, not the pin's, once the pad's window has
  ;; gone to the pin.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (let ((pinned (pinned-cell wm)))
          (is (null (cell-windows pinned)) "fixture: the pin holds a window")
          (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (is (eq :moved (run-command wm #'move-window p
                                      (pinned-context wm) pad))
              "fixture: the window did not move into the pin")
          (is (member p (cell-windows pinned))
              "the pin does not hold the window that moved")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (not (eq pinned where))
                "the keyboard followed the window into the pinned cell")
            (is (eq a window)
                "the keyboard did not stay with the base's focus")
            (is (eq (presented-cell wm) where)
                "the keyboard is not in the base")))))))

(test move-window-of-a-shown-pad-window-into-a-base-that-holds-it-leaves-the-keyboard-with-it-in-the-base
  ;; SL-030 user ruling (2026-12-15): the keyboard follows the window out of
  ;; the overlay into the base.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a p) (list p))
        (let ((base (presented-cell wm)))
          (is (floating-in-p wm pad p) "fixture: the window does not float in the pad")
          (is (member p (tree-windows (cell-tree base)))
              "fixture: the base does not tile the window")
          (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'move-window p
                                                      (current-context wm) pad)))
            (is (null warnings) "move-window warned: ~S" warnings)
            (is (eq :detached outcome)
                "move-window answered ~S, not :detached" outcome))
          (is (not (floating-in-p wm pad p))
              "the window still floats in the pad")
          (is-true (tree-child (cell-tree base) p)
                   "the base lost its tile of the window")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq p window)
                "the keyboard did not follow the window out of the pad")
            (is (eq base where)
                "the keyboard is not in the base")))))))

(test focus-window-refuses-a-window-only-a-hidden-pad-holds
  ;; EX-5: summoning the pad is the user's act; FOCUS-WINDOW refuses and the pad
  ;; stays hidden.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat)
          (base-pad-wm (list a) (list p) :shown nil)
        (let ((base (presented-cell wm))
              (before (context-state wm)))
          (is (null (shown-pad wm)) "fixture: the pad is shown")
          (is (null (showing-cell p wm)) "fixture: a shown cell shows the window")
          (multiple-value-bind (warnings result)
              (warnings-from (lambda () (run-command wm #'focus-window p)))
            (declare (ignore result))
            (is (= 1 (length warnings))
                "focus-window did not refuse once: ~S" warnings)
            (when warnings
              (is (search "only in a context outside the sequence"
                          (first warnings))
                  "the refusal does not say the window is only outside it: ~S"
                  warnings)))
          (is (floating-in-p wm pad p)
              "the refusal took the window out of the hidden pad")
          (is (null (shown-pad wm)) "focus-window summoned the pad")
          (is (null (current-pad-of wm)) "focus-window made the pad current")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq a window) "focus-window moved the keyboard")
            (is (eq base where) "focus-window moved the keyboard's cell"))
          (is (equal before (context-state wm))
              "the refusal changed the WM"))))))

(test focus-window-focuses-a-window-a-hidden-pad-and-a-sequence-context-hold
  ;; EX-5: the hidden pad does not hide the window from the ordinary path.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '()
                              :contexts (list (list :tree (list 'share-h nil p)
                                                    :name "web"))
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (web (find-context wm "web"))
             (seat (wm-seat wm)))
        (is (null (shown-pad wm)) "fixture: the pad is shown")
        (is (null (showing-cell p wm)) "fixture: a shown cell shows the window")
        (run-command wm #'focus-window p)
        (is (eq web (current-context wm))
            "the context that holds the window did not become current")
        (is (null (shown-pad wm)) "focus-window summoned the pad")
        (is (floating-in-p wm pad p)
            "focus-window moved the window out of the hidden pad")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window) "focus-window did not focus the window")
          (is (eq (cell-of wm web) where)
              "the keyboard is not in the context that holds the window"))))))

(test toggle-pinned-focus-from-a-pad-window-goes-to-the-pin
  ;; EX-5: it is a pin command, and the pad has its own toggle.
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (multiple-value-bind (wm pad seat)
          (base-pad-wm (list a) (list p) :pin (list q))
        (let ((pinned (pinned-cell wm)))
          (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (run-command wm #'toggle-pinned-focus)
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq q window)
                "toggle-pinned-focus did not focus the pin's window")
            (is (eq pinned where)
                "the keyboard is not in the pinned cell")))))))

(test toggle-floating-refuses-a-window-the-pin-and-a-hidden-pad-both-hold
  ;; F-1, F-4: the mirror of the refusal above, with the keyboard in the pin
  ;; and the window in a pad that is not shown. The refusal names the pad, by
  ;; the name the fixture gave it, and changes nothing.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat)
          (base-pad-wm (list a) (list p) :pin (list p) :shown nil)
        (let ((base (current-context wm))
              (pinned (pinned-cell wm)))
          (is (null (shown-pad wm)) "fixture: the pad is shown")
          (take-focus seat p wm)
          (is (eq pinned (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pin")
          (is (floating-in-p wm (pinned-context wm) p)
              "fixture: the pin does not float the window")
          (is (floating-in-p wm pad p)
              "fixture: the hidden pad does not float the window")
          (let ((before (context-state wm))
                (focus (multiple-value-list (keyboard-focus seat wm))))
            (multiple-value-bind (warnings result)
                (warnings-from (lambda () (run-command wm #'toggle-floating)))
              (declare (ignore result))
              (is (= 1 (length warnings))
                  "the toggle did not refuse once: ~S" warnings)
              (when warnings
                (is (search "pad \"pad\"" (first warnings))
                    "the refusal does not name the pad that holds it: ~S"
                    warnings)))
            (is (floating-in-p wm (pinned-context wm) p)
                "the refusal took the window out of the pin")
            (is (floating-in-p wm pad p)
                "the refusal took the window out of the hidden pad")
            (is (not (cell-holds-window-p (cell-of wm base) p))
                "the refusal put the window in the current context")
            (is (equal focus (multiple-value-list (keyboard-focus seat wm)))
                "the refusal moved the keyboard")
            (is (equal before (context-state wm))
                "the refusal changed the WM")))))))

(test toggle-floating-on-a-pad-window-the-current-context-also-tiles
  ;; F-2: MOVE-WINDOW answers :DETACHED when the current context already holds
  ;; the window, so the pad's float drops and the base's tile stays. The
  ;; toggle then focuses the window where the base shows it, as on a pin.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a p) (list p))
        (let ((cell (presented-cell wm))
              (pad-cell (cell-of wm pad)))
          (is (floating-in-p wm pad p) "fixture: the pad does not float it")
          (is (member p (tree-windows (cell-tree cell)))
              "fixture: the current context does not tile the window")
          (is (eq pad-cell (nth-value 1 (keyboard-focus seat wm)))
              "fixture: the keyboard is not in the pad")
          (multiple-value-bind (warnings result)
              (warnings-from (lambda () (run-command wm #'toggle-floating)))
            (declare (ignore result))
            (is (null warnings) "the toggle warned: ~S" warnings))
          (is (not (floating-in-p wm pad p))
              "the toggled window still floats in the pad")
          (is (member p (tree-windows (cell-tree cell)))
              "the toggled window is no longer tiled in the current context")
          (is (not (floating-in-p wm (current-context wm) p))
              "the toggled window floats in the current context")
          (multiple-value-bind (window where) (keyboard-focus seat wm)
            (is (eq p window) "the keyboard left the window that moved")
            (is (eq cell where)
                "the keyboard is not in the presented cell")))))))

(test detach-window-of-a-pad-window-from-another-context-keeps-the-keyboard-in-the-pad
  ;; F-3: DETACH-WINDOW from a sequence context that also holds the window
  ;; does not take the keyboard out of the pad, which still shows it.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '()
                              :contexts (list (list :tree (list 'share-h nil p)
                                                    :name "web"))
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (web (find-context wm "web"))
             (seat (wm-seat wm)))
        (summon-pad pad seat wm)
        (take-focus seat p wm)
        (is (member p (cell-windows (cell-of wm web)))
            "fixture: the other context does not hold the window")
        (is (eq (cell-of wm pad) (nth-value 1 (keyboard-focus seat wm)))
            "fixture: the keyboard is not in the pad")
        (multiple-value-bind (warnings result)
            (warnings-from (lambda () (run-command wm #'detach-window p web)))
          (declare (ignore result))
          (is (null warnings) "detach-window warned: ~S" warnings))
        (is (not (cell-holds-window-p (cell-of wm web) p))
            "detach-window left the window in the other context")
        (is (floating-in-p wm pad p)
            "detach-window took the window out of the pad")
        (multiple-value-bind (window where) (keyboard-focus seat wm)
          (is (eq p window) "detach-window moved the keyboard off the window")
          (is (eq (cell-of wm pad) where)
              "detach-window moved the keyboard out of the pad"))))))

;;; Window claims (SL-030 PHASE-04, design § The claim): a one-shot promise that
;;; the next new window a predicate accepts goes to a named context as a float,
;;; at a box, with a callback once it is adopted. ADOPT-NEW-WINDOWS sweeps the
;;; dead claims first, then binds the oldest claim that matches, and calls the
;;; callbacks once the new marks are cleared.

(test add-window-claim-refuses-a-bad-box-and-replaces-nothing
  ;; F-5, F-3: the box comes from user config, so it is checked when the claim
  ;; is made. An unchecked one would fail inside adoption, and every manage
  ;; sequence would retry the same failure. A refused box stores nothing, and
  ;; leaves whatever the key already held. No box at all is not a bad one: it
  ;; asks for normal placement.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (other (ensure-pad "other" wm))
         (box '(1/4 1/4 1/2 1/2))
         (bad-boxes (list '(0 0 0 1/2) '(0 0 1/2) :box))
         (refuse (lambda (bad)
                   (signals error
                     (orrery.wm::add-window-claim :notes (app-id-p "notes") other :box bad
                                                  :lifetime 100 :wm wm)))))
    (dolist (bad bad-boxes)
      (funcall refuse bad)
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "a claim with box ~S was left pending" bad)
      (is (null (orrery.wm::wm-window-claims wm))
          "a claim with box ~S was stored" bad))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box box
                                 :lifetime 100 :wm wm)
    (dolist (bad bad-boxes)
      (funcall refuse bad)
      (is-true (orrery.wm::window-claim-pending-p :notes wm)
               "a claim with box ~S dropped the good claim" bad)
      (is (= 1 (length (orrery.wm::wm-window-claims wm)))
          "a claim with box ~S left ~D claims under the key" bad
          (length (orrery.wm::wm-window-claims wm)))
      (let ((claim (orrery.wm::window-claim-by-key :notes wm)))
        (is (eq pad (orrery.wm::window-claim-context claim))
            "a claim with box ~S moved the good claim's context" bad)
        (is (equalp box (rect-form (orrery.wm::window-claim-box claim)))
            "a claim with box ~S changed the good claim's box" bad)))
    (orrery.wm::add-window-claim :plain (app-id-p "plain") pad
                                 :lifetime 100 :wm wm)
    (is-true (orrery.wm::window-claim-pending-p :plain wm)
             "a claim without a box was not stored")))

(test add-window-claim-replaces-the-claim-under-the-same-key
  ;; One claim per key: the newer one's context and box are in force, and it is
  ;; the one at the end of the list.
  (let* ((wm (make-pad-wm :pads '()))
         (replaced (find-context wm "pad"))
         (replacement (ensure-pad "replacement" wm))
         (replaced-box '(1/4 1/4 1/2 1/2))
         (replacement-box '(0 0 1/3 1/3)))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") replaced :box replaced-box
                                 :lifetime 100 :wm wm)
    (orrery.wm::add-window-claim :notes (app-id-p "notes") replacement :box replacement-box
                                 :lifetime 100 :wm wm)
    (is (= 1 (length (orrery.wm::wm-window-claims wm)))
        "the WM holds ~D claims under one key"
        (length (orrery.wm::wm-window-claims wm)))
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (is (floating-in-p wm replacement window)
          "the window went to the context of the claim that was replaced")
      (is (not (floating-in-p wm replaced window))
          "the replaced claim's pad holds the window")
      (is (equalp replacement-box (floating-box-form wm replacement window))
          "the window took the replaced claim's box")
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "the claim is still pending after its window arrived"))))

(test box-problem-is-exported-from-the-model
  ;; EX-2: the claim checks the box with the restart-state reader's check, so
  ;; the wm side can see it.
  (is (eq :external (nth-value 1 (find-symbol "BOX-PROBLEM" :orrery.model)))
      "orrery.model does not export box-problem, which a claim checks its box with"))

(test a-claimed-window-floats-in-the-claimed-context-at-the-claims-box-leaving-the-workspace-alone
  ;; EX-4: no seat, no focus, no tree edit, no hint taken: the window goes
  ;; straight to the claimed context as a float, and the workspace is as it was.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                            :pads '() :area '(0 0 100 100)
                            :seats (list (make-seat :one) (make-seat :two))))
           (pad (find-context wm "pad"))
           (cell (presented-cell wm))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm)))
           (box '(1/5 1/5 3/5 3/5)))
      (take-focus two b wm)
      (set-hint cell b :bottom)
      (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box box
                                   :lifetime 100 :wm wm)
      (let ((tree (cell-tree cell))
            (hint (cell-hint cell))
            (focus (list (multiple-value-list (keyboard-focus one wm))
                         (multiple-value-list (keyboard-focus two wm)))))
        (focus-sent wm)
        (let ((window (arriving-window wm "notes")))
          (adopt-windows wm)
          (is (not (orrery.wm::window-new-p window))
              "the claimed window is still new")
          (is (floating-in-p wm pad window)
              "the claimed window does not float in the claimed pad")
          (is (equalp box (floating-box-form wm pad window))
              "the claimed window did not take the claim's box")
          (is (not (cell-holds-window-p cell window))
              "the claimed window was placed in the current context")
          (is (eq tree (cell-tree cell))
              "adopting a claimed window changed the current context's tree")
          (is (eq hint (cell-hint cell))
              "adopting a claimed window took the insertion hint")
          (is (equal focus (list (multiple-value-list (keyboard-focus one wm))
                                 (multiple-value-list (keyboard-focus two wm))))
              "adopting a claimed window moved a seat's focus")
          (is (null (focus-sent wm))
              "adopting a claimed window sent a focus request"))))))

(test a-claimed-windows-box-is-a-rect-and-the-claimed-cells-plan-floats-it
  ;; F-1: the claim is given a list, and a child's box is a rect.
  (let* ((wm (make-pad-wm :pads '() :area '(0 0 100 100)))
         (pad (find-context wm "pad"))
         (box '(1/4 1/4 1/2 1/2)))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box box
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (let ((stored (floating-box (cell-of wm pad) window)))
        (is (typep stored 'rect)
            "the claim stored ~S as its window's box, not a rect" stored)
        (is (equalp box (floating-box-form wm pad window))
            "the rect the claim stored is not the box it was given"))
      (let ((plan (fresh-plan wm (cell-of wm pad))))
        (is (equal (list window)
                   (floating-windows (plan-floating plan)))
            "the claimed cell's plan floats ~S, not just its claimed window"
            (floating-windows (plan-floating plan)))))))

(test a-claim-already-bound-to-a-window-takes-it-even-though-its-predicate-refuses-it
  ;; F-4: the binding names the window, not the predicate, so a retried
  ;; adoption finds the same claim and the window goes where that claim says.
  (let* ((wm (make-pad-wm :pads '() :area '(0 0 100 100)))
         (pad (find-context wm "pad"))
         (base (current-context wm))
         (box '(1/5 1/5 3/5 3/5)))
    (let* ((claim (orrery.wm::add-window-claim :notes (constantly nil) pad :box box
                                               :lifetime 100 :wm wm))
           (window (arriving-window wm "notes")))
      (setf (orrery.wm::window-claim-window claim) window)
      (adopt-windows wm)
      (is (not (orrery.wm::window-new-p window)) "the bound window is still new")
      (is (floating-in-p wm pad window)
          "the bound window did not float in its claim's context")
      (is (equalp box (floating-box-form wm pad window))
          "the bound window did not take its claim's box")
      (is (not (cell-holds-window-p (cell-of wm base) window))
          "the bound window was placed in the current context")
      (is (null (orrery.wm::wm-window-claims wm))
          "the settled claim is still one of the WM's claims"))))

(test the-older-claim-of-two-matching-claims-takes-the-window-and-the-younger-waits
  ;; EX-6: two pads that launch the same application. The older claim wins; that
  ;; is arbitration, not a promise about which launch opened the window.
  (let* ((wm (make-pad-wm :pads '()))
         (older (find-context wm "pad"))
         (younger (ensure-pad "younger" wm))
         (older-box '(0 0 1/2 1/2))
         (younger-box '(1/2 1/2 1/2 1/2)))
    (orrery.wm::add-window-claim :older (constantly t) older :box older-box
                                 :lifetime 100 :wm wm)
    (orrery.wm::add-window-claim :younger (constantly t) younger :box younger-box
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (is (floating-in-p wm older window)
          "the younger claim took the window")
      (is (not (floating-in-p wm younger window))
          "the younger claim's pad holds the window too")
      (is (equalp older-box (floating-box-form wm older window))
          "the window did not take the older claim's box")
      (is-false (orrery.wm::window-claim-pending-p :older wm)
                "the older claim still waits after its window arrived")
      (is-true (orrery.wm::window-claim-pending-p :younger wm)
               "the younger claim stopped waiting for a window it did not take"))))

(test window-claim-pending-p-holds-through-a-retried-adoption-and-the-retry-places-the-window-once
  ;; EX-5, EX-6: a claim bound to a window whose adoption must retry is still
  ;; pending, so a second launch is refused; the retry finds the same claim and
  ;; leaves the window in the claimed cell once.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (base (current-context wm))
         (ran '()))
    (orrery.wm::add-window-claim
     :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
     :callback (lambda (window) (push window ran))
     :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm :signals '(:set-tiled))
      (is (orrery.wm::window-new-p window)
          "fixture: the adoption did not fail, so nothing retries")
      (is-true (orrery.wm::window-claim-pending-p :notes wm)
               "the claim stopped being pending while its adoption retried")
      (is (null ran) "the claim's callback ran before its window was adopted")
      (adopt-windows wm)
      (is (not (orrery.wm::window-new-p window)) "the retry left the window new")
      (is (= 1 (count window (cell-windows (cell-of wm pad))))
          "the window floats in the claimed pad ~D times"
          (count window (cell-windows (cell-of wm pad))))
      (is (not (cell-holds-window-p (cell-of wm base) window))
          "the retried window was also placed in the current context")
      (is (equal (list window) ran) "the callback ran ~D times" (length ran))
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "the claim is still pending after its adoption completed")
      (is (null (orrery.wm::wm-window-claims wm))
          "the adopted claim is still one of the WM's claims"))))

(test a-claim-whose-window-closes-before-adoption-is-released-by-the-next-sweep
  ;; F-12, EX-3: river closes the window before its adoption completes and the
  ;; reap drops it, with no other window arriving. The claim must not outlive
  ;; the sequence that could clear it: an adoption with no new window sweeps.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (ran '()))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
                                 :callback (lambda (window) (push window ran))
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm :signals '(:set-tiled))
      (is (orrery.wm::window-new-p window) "fixture: the adoption did not fail")
      (is (= 1 (length (orrery.wm::wm-window-claims wm)))
          "fixture: the failed adoption left no claim to sweep")
      (setf (window-closed-p window) t)
      (setf (wm-windows wm) (remove window (wm-windows wm)))
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "a claim bound to a closed window is still pending")
      (adopt-windows wm)
      (is (null (orrery.wm::wm-window-claims wm))
          "an adoption with no new window left the dead claim in the WM")
      (is (null ran) "a released claim's callback ran"))))

(test a-claim-whose-context-closed-is-dropped-and-the-window-lands-in-the-current-context
  ;; F-13, EX-3: the context was closed after the claim was made, so the claim
  ;; is dropped and the window, if it comes, is placed as any other.
  (let* ((wm (make-pad-wm :contexts (list (list :name "web")) :pads '()))
         (web (find-context wm "web"))
         (base (current-context wm))
         (ran '()))
    (orrery.wm::add-window-claim
     :notes (app-id-p "notes") web :box '(1/4 1/4 1/2 1/2)
     :callback (lambda (window) (push window ran))
     :lifetime 100 :wm wm)
    (remove-context wm web)
    (is (null (find-context wm "web")) "fixture: the context is still one of the WM's")
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (is (member window (cell-windows (cell-of wm base)))
          "the window did not land in the current context")
      (is (null (rest (window-contexts wm window)))
          "the window is in ~D contexts" (length (window-contexts wm window)))
      (is (null ran) "a dropped claim's callback ran")
      (is (null (orrery.wm::wm-window-claims wm))
          "the claim whose context closed is still one of the WM's claims")
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "a claim whose context closed is still pending"))))

(test an-expired-claim-drops-and-a-later-window-lands-in-the-current-context
  ;; EX-6: no window matched before the deadline. No test reads a clock: NOW far
  ;; past any deadline is what the test passes.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (base (current-context wm))
         (later most-positive-fixnum))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
                                 :lifetime 1 :wm wm)
    (adopt-windows wm :now later)
    (is-false (orrery.wm::window-claim-pending-p :notes wm)
              "an expired claim is still pending")
    (is (null (orrery.wm::wm-window-claims wm))
        "the expired claim is still one of the WM's claims")
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm :now later)
      (is (member window (cell-windows (cell-of wm base)))
          "a window whose claim expired did not land in the current context")
      (is (not (floating-in-p wm pad window))
          "a window whose claim expired floated in the claimed pad"))))

(test a-claim-whose-predicate-signals-is-reported-and-another-window-is-adopted-normally
  ;; RV-167 F-2: a claim's predicate that signals counts as no match: the
  ;; failure is reported through CALL-CONTAINED, the window is adopted as any
  ;; other, and the claim stays pending until its own deadline.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (base (current-context wm)))
    (orrery.wm::add-window-claim
     :broken (lambda (window)
               (declare (ignore window))
               (error "the test's predicate failed"))
     pad :box '(1/4 1/4 1/2 1/2)
     :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "editor")))
      (let ((reports (contained-in (adopt-windows wm))))
        (is (= 1 (length reports)) "not one report: ~S" reports)
        (is (search "window claim" (first (first reports)))
            "the report does not name the claim: ~S" reports)
        (is (eq 'simple-error (second (first reports)))
            "the report does not name the failure: ~S" reports))
      (is (not (orrery.wm::window-new-p window))
          "the window was left new")
      (is (member window (cell-windows (cell-of wm base)))
          "the window did not land in the current context")
      (is (not (floating-in-p wm pad window))
          "the window floated in the pad of the signalling claim")
      (is (orrery.wm::window-claim-pending-p :broken wm)
          "the signalling predicate's claim is not pending")
      (let ((claim (orrery.wm::window-claim-by-key :broken wm)))
        (is (not (null claim))
            "the claim is no longer one of the WM's claims")
        (is (null (orrery.wm::window-claim-window claim))
            "the claim was bound despite its signalling predicate"))
      (adopt-windows wm :now most-positive-fixnum)
      (is-false (orrery.wm::window-claim-pending-p :broken wm)
                "the expired claim is still pending")
      (is (null (orrery.wm::wm-window-claims wm))
          "the expired claim is still one of the WM's claims"))))

(test a-callback-that-signals-is-reported-and-no-claim-stays-pending
  ;; EX-4, EX-6: the callback runs as a unit (CALL-UNIT), so a serious condition
  ;; it signals is reported and contained: the other callback runs, both windows
  ;; stay adopted, and neither claim is left pending.
  (let* ((wm (make-pad-wm :pads '()))
         (first-pad (find-context wm "pad"))
         (second-pad (ensure-pad "second" wm))
         (ran '()))
    (orrery.wm::add-window-claim
     :first (app-id-p "first") first-pad :box '(0 0 1/2 1/2)
     :callback (lambda (window)
                 (declare (ignore window))
                 (error "the test's callback failed"))
     :lifetime 100 :wm wm)
    (orrery.wm::add-window-claim
     :second (app-id-p "second") second-pad :box '(1/2 1/2 1/2 1/2)
     :callback (lambda (window) (push window ran))
     :lifetime 100 :wm wm)
    (let ((one (arriving-window wm "first"))
          (two (arriving-window wm "second")))
      (let ((reports (contained-in (adopt-windows wm))))
        (is (= 1 (length reports)) "not one report: ~S" reports)
        (is (search "window claim" (first (first reports)))
            "the report does not name the claim's callback: ~S" reports)
        (is (eq 'simple-error (second (first reports)))
            "the report does not name the failure: ~S" reports))
      (is (not (orrery.wm::window-new-p one))
          "the signalling callback's window was left new")
      (is (not (orrery.wm::window-new-p two))
          "the window whose callback did not signal was left new")
      (is (floating-in-p wm first-pad one)
          "the first window is not in its claimed pad")
      (is (floating-in-p wm second-pad two)
          "the second window is not in its claimed pad")
      (is (equal (list two) ran)
          "a signalling callback stopped the other callbacks: ~S" ran)
      (is-false (orrery.wm::window-claim-pending-p :first wm)
                "the signalling callback's claim is still pending")
      (is-false (orrery.wm::window-claim-pending-p :second wm)
                "the second claim is still pending")
      (is (null (orrery.wm::wm-window-claims wm))
          "a claim is still one of the WM's claims")
      ;; Adopting once more: a second report from any later step is caught.
      (is (null (contained-in (adopt-windows wm)))
          "a second adoption reported the contained failure again"))))

(test a-callback-that-edits-and-signals-undoes-its-edit-and-not-the-adoption
  ;; PHASE-05 EX-1: each callback is one unit, run after the adoption, so a
  ;; failing callback's own edits roll back while the window stays adopted and
  ;; placed, the other callback runs and no claim stays pending.
  (let* ((wm (make-pad-wm :pads '()))
         (first-pad (find-context wm "pad"))
         (second-pad (ensure-pad "second" wm))
         (names-before (context-names wm))
         (ran '()))
    (orrery.wm::add-window-claim
     :first (app-id-p "first") first-pad :box '(0 0 1/2 1/2)
     :callback (lambda (window)
                 (declare (ignore window))
                 (rename-current-context wm)
                 (error "the test's callback failed after an edit"))
     :lifetime 100 :wm wm)
    (orrery.wm::add-window-claim
     :second (app-id-p "second") second-pad :box '(1/2 1/2 1/2 1/2)
     :callback (lambda (window) (push window ran))
     :lifetime 100 :wm wm)
    (let ((one (arriving-window wm "first"))
          (two (arriving-window wm "second")))
      (is (= 1 (length (contained-in (adopt-windows wm)))) "not one report")
      (is (equal names-before (context-names wm)) "the failed callback's edit stayed")
      (is (floating-in-p wm first-pad one) "the adoption was undone with the callback")
      (is (not (orrery.wm::window-new-p one)) "the window was left new")
      (is (equal (list two) ran) "the other callback did not run: ~S" ran)
      (is (null (orrery.wm::wm-window-claims wm)) "a claim is still one of the WM's claims"))))

(test two-claim-callbacks-each-see-both-claims-settled-and-both-windows-adopted
  ;; F-5: the claims are removed before any callback runs, so no callback can
  ;; see a claim pending -- its own or the other's -- or the other window new.
  (let* ((wm (make-pad-wm :pads '()))
         (first-pad (find-context wm "pad"))
         (second-pad (ensure-pad "second" wm))
         (seen '()))
    (let ((one (arriving-window wm "first"))
          (two (arriving-window wm "second")))
      (flet ((record (name other)
               (push (list name
                           (orrery.wm::window-claim-pending-p :first wm)
                           (orrery.wm::window-claim-pending-p :second wm)
                           (orrery.wm::wm-window-claims wm)
                           (orrery.wm::window-new-p other))
                     seen)))
        (orrery.wm::add-window-claim
         :first (app-id-p "first") first-pad :box '(0 0 1/2 1/2)
         :callback (lambda (window) (declare (ignore window)) (record 'first two))
         :lifetime 100 :wm wm)
        (orrery.wm::add-window-claim
         :second (app-id-p "second") second-pad :box '(1/2 1/2 1/2 1/2)
         :callback (lambda (window) (declare (ignore window)) (record 'second one))
         :lifetime 100 :wm wm)
        (adopt-windows wm)
        (is (floating-in-p wm first-pad one)
            "the first window is not in its claimed pad")
        (is (floating-in-p wm second-pad two)
            "the second window is not in its claimed pad")
        (is (equal (list (list 'second nil nil nil nil)
                         (list 'first nil nil nil nil))
                   seen)
            "the callbacks saw ~S" seen)))))

(test a-settling-of-adopted-claims-runs-when-the-loop-signals
  ;; F-2: a window later in the loop fails its greet. The claim of the window
  ;; already adopted is still settled, however the loop ends: it is removed and
  ;; its callback runs once, and the failed window stays new for a retry.
  (let* ((wm (make-pad-wm :pads '() :area '(0 0 100 100)))
         (pad (find-context wm "pad"))
         (ran '()))
    (orrery.wm::add-window-claim
     :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
     :callback (lambda (window) (push window ran))
     :lifetime 100 :wm wm)
    (let ((claimed (arriving-window wm "notes"))
          (unclaimed (arriving-window wm "other")))
      (let ((requests (adopt-windows wm :signals '((:set-tiled 2)))))
        (is-true (find :error requests :key #'car)
                 "fixture: the second window's greet did not fail: ~S" requests)
        (is (not (orrery.wm::window-new-p claimed))
            "the claimed window was left new by a later window's failure")
        (is (floating-in-p wm pad claimed)
            "the claimed window is not in its claimed pad")
        (is (equal (list claimed) ran)
            "the settled claim's callback ran ~D times with ~S"
            (length ran) ran)
        (is-false (orrery.wm::window-claim-pending-p :notes wm)
                  "the settled claim is still pending")
        (is (null (orrery.wm::wm-window-claims wm))
            "the settled claim is still one of the WM's claims")
        (is-true (orrery.wm::window-new-p unclaimed)
                 "the window whose greet failed is no longer new")))))

(test a-settled-claim-whose-window-closed-gets-no-callback
  ;; F-2: a window adopted and then closed before its claim settled is gone; its
  ;; claim goes with it, and its callback is not called for a window that no
  ;; longer exists.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (ran '())
         (claim (orrery.wm::add-window-claim
                 :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
                 :callback (lambda (window) (push window ran))
                 :lifetime 100 :wm wm))
         (window (arriving-window wm "notes")))
    (setf (orrery.wm::window-claim-window claim) window)
    (setf (orrery.wm::window-new-p window) nil)
    (setf (window-closed-p window) t)
    (adopt-windows wm)
    (is (null ran) "a callback ran for a window that closed before it settled")
    (is (null (orrery.wm::wm-window-claims wm))
        "the settled claim of a closed window is still one of the WM's claims")))

(test every-claim-callback-runs-once-after-the-loop-and-sees-its-window-adopted
  ;; EX-4: the callbacks run after the new marks clear, so none can make a
  ;; window be adopted twice, and each sees its window adopted and placed.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (seen '()))
    (orrery.wm::add-window-claim
     :notes (app-id-p "notes") pad :box '(1/4 1/4 1/2 1/2)
     :callback (lambda (window)
                 (push (list window
                             (orrery.wm::window-new-p window)
                             (floating-in-p wm pad window))
                       seen))
     :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (adopt-windows wm)
      (is (equal (list (list window nil t)) seen)
          "the callbacks saw ~S" seen))))

;;; Pad arrival (SL-030 PHASE-04, design § A pad's claim): the claim's callback.
;;; It gives the arrival the summoning seat's keyboard only while the pad is
;;; still shown, the seat is live, and its keyboard is on the window and cell the
;;; summon left it on. Each case below is one row of the design's table.

(test pad-arrival-under-another-shown-pad-stays-hidden-when-the-window-arrives
  ;; Row 1: summon A (empty, so it launches), summon B, then A's window arrives:
  ;; it joins A, hidden; B stays shown; no seat's focus changes.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (other (ensure-pad "other" wm))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (summon-pad pad seat wm)
      (summon-pad other seat wm)
      (is (eq other (shown-pad wm)) "fixture: the second pad is not the shown one")
      (pad-arrival-claim pad wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (is (floating-in-p wm pad window)
            "the late window did not join the pad that launched")
        (is (eq other (shown-pad wm))
            "the arriving window changed the shown pad")
        (is (null (showing-cell window wm))
            "the window of a pad that is not shown is shown")
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq a focused) "the late window took the keyboard")
          (is (eq cell where) "the late window moved the keyboard's cell"))
        (is (null (focus-sent wm))
            "the late window sent a focus request")))))

(test pad-arrival-requests-nothing-when-the-window-arrives-after-a-base-window-took-the-keyboard
  ;; Row 2: the user has moved on. The window joins the shown pad, and the base
  ;; window keeps the keyboard.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (summon-pad pad seat wm)
      (is (equal (list seat a cell) (summoner-of wm))
          "fixture: the empty pad's summon recorded another keyboard")
      (take-focus seat b wm)
      (pad-arrival-claim pad wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (is-true (pad-shown-p wm) "the arriving window hid its pad")
        (is (member window (owned-windows wm (cell-of wm pad)))
            "the late window did not join the shown pad")
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq b focused)
              "the late window took the keyboard from the base window")
          (is (eq cell where) "the late window moved the keyboard's cell"))
        (is (null (focus-sent wm)) "the late window sent a focus request")))))

(test pad-arrival-focuses-the-arrival-for-the-seat-that-summoned-last
  ;; Row 3: seat 1 summons the empty pad and hides it; seat 2 summons it before
  ;; the window opens, so seat 2, and only seat 2, gets the focus.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pads '() :area '(0 0 100 100)
                            :seats (list (make-seat :one) (make-seat :two))))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (one (first (wm-seats wm)))
           (two (second (wm-seats wm)))
           (base (presented-cell wm)))
      (focus-in-order two base (list a))
      (summon-pad pad one wm)
      (setf (pad-shown-p wm) nil)
      (is (null (summoner-of wm)) "fixture: the hide kept the summon")
      (summon-pad pad two wm)
      (is (equal (list two a base) (summoner-of wm))
          "fixture: the second summon recorded another keyboard")
      (pad-arrival-claim pad wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (multiple-value-bind (focused where) (keyboard-focus two wm)
          (is (eq window focused)
              "the seat that summoned last did not get the arrival")
          (is (eq cell where) "the arriving window's focus is not in the pad"))
        (multiple-value-bind (focused where) (keyboard-focus one wm)
          (is (eq a focused) "the arrival moved the other seat's keyboard")
          (is (eq base where) "the arrival moved the other seat's keyboard's cell"))
        (is (equal (list (list :focus :two (window-proxy window)))
                   (focus-sent wm))
            "the arrival sent focus requests other than the summoning seat's")))))

(test pad-arrival-requests-nothing-when-the-window-arrives-after-a-hide-and-a-focus-free-show
  ;; Row: hide, then show without a focus request. The hide cleared the recorded
  ;; summon, so the show cannot revive it.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (summon-pad pad seat wm)
      (setf (pad-shown-p wm) nil)
      (is-true (setf (pad-shown-p wm) t) "fixture: the pad is not shown again")
      (is (null (summoner-of wm))
          "fixture: a focus-free show revived a summon")
      (pad-arrival-claim pad wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (is (floating-in-p wm pad window) "the late window did not join the pad")
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq a focused)
              "a focus-free show let the arrival take the keyboard")
          (is (eq cell where) "the arrival moved the keyboard's cell"))
        (is (null (focus-sent wm)) "the arrival sent a focus request")))))

(test pad-arrival-claim-stays-pending-through-a-hide-and-a-replacing-summon
  ;; Design's table: hide or replace while the claim waits leaves it pending.
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad"))
         (other (ensure-pad "other" wm))
         (seat (wm-seat wm)))
    (summon-pad pad seat wm)
    (pad-arrival-claim pad wm)
    (is-true (orrery.wm::window-claim-pending-p pad wm)
             "fixture: the claim is not pending")
    (setf (pad-shown-p wm) nil)
    (is-true (orrery.wm::window-claim-pending-p pad wm)
             "hiding the pad dropped its waiting claim")
    (summon-pad other seat wm)
    (is-true (orrery.wm::window-claim-pending-p pad wm)
             "summoning another pad dropped the waiting claim")))

(test pad-arrival-requests-nothing-when-the-summoner-is-no-longer-live-as-the-window-arrives
  ;; A summoning seat river removed gets no focus request.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (summon-pad pad seat wm)
      (focus-sent wm)
      (setf (orrery.wm::seat-removed-p seat) t)
      (is (null (orrery.wm::live-seats wm)) "fixture: the seat is still live")
      (pad-arrival-claim pad wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (is (floating-in-p wm pad window) "the late window did not join the pad")
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq a focused)
              "a removed seat's keyboard moved for the arrival")
          (is (eq cell where) "the arrival moved a removed seat's cell"))
        (is (null (focus-sent wm))
            "a removed seat got a focus request for the arrival")))))

(test pad-arrival-focuses-the-arrival-for-the-seat-that-summoned-an-empty-pad
  ;; The positive case: summon an empty pad, nothing moves, and the arrival
  ;; takes the summoning seat's keyboard in the pad.
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                            :pads '() :area '(0 0 100 100)))
           (pad (find-context wm "pad"))
           (cell (cell-of wm pad))
           (seat (wm-seat wm))
           (base (presented-cell wm)))
      (is (null (cell-windows (cell-of wm pad))) "fixture: the pad holds a window")
      (summon-pad pad seat wm)
      (is (equal (list seat a base) (summoner-of wm))
          "fixture: the empty pad's summon moved the keyboard")
      (pad-arrival-claim pad wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "notes")))
        (adopt-windows wm)
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq window focused)
              "the arrival did not take the summoning seat's keyboard")
          (is (eq cell where) "the arrival's focus is not in the pad"))
        (is (equal (list (list :focus (seat-proxy seat) (window-proxy window)))
                   (focus-sent wm))
            "the arrival did not send the one focus request for that seat")))))

(test pad-arrival-requests-nothing-when-the-keyboard-holds-the-window-in-another-cell
  ;; RV-167 F-4: the summon recorded (seat W cell1); the user switches to a
  ;; second context whose focus is the same W in cell2, so the arrival must not
  ;; take the keyboard on the window's identity alone.
  (destructuring-bind (a) (adopted-windows :a)
    (let ((*pads* '()))
      (define-pad "term" :app-id "pad-term" :spawn (lambda () nil))
      (let* ((wm (make-pad-wm :pad "term" :pads '()
                              :tree (list 'share-h nil a) :focus (list a)
                              :pinned '()
                              :contexts (list (list :tree (list 'share-h nil a)
                                                    :focus (list a)
                                                    :name "web"))
                              :area '(0 0 100 100)))
             (pad (find-context wm "term"))
             (seat (wm-seat wm))
             (cell (presented-cell wm))
             (second-cell (cell-of wm "web")))
        (run-command wm #'show-pad "term")
        (is (equal (list seat a cell) (summoner-of wm))
            "fixture: the empty pad's summon recorded another keyboard")
        (switch-to-context wm (find-context wm "web"))
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq a focused) "fixture: the keyboard is not on the window")
          (is (eq second-cell where)
              "fixture: the keyboard is not in the second context")
          (is (not (eq cell where)) "fixture: both contexts share a cell"))
        (focus-sent wm)
        (let ((window (arriving-window wm "pad-term")))
          (adopt-windows wm)
          (is (floating-in-p wm pad window) "the late window did not join the pad")
          (is (null (focus-sent wm))
              "the arrival took the keyboard though the window changed cell")
          (multiple-value-bind (focused where) (keyboard-focus seat wm)
            (is (eq a focused) "the arrival took the keyboard")
            (is (eq second-cell where) "the arrival moved the keyboard's cell")))))))

;;; The pad commands (SL-030 PHASE-05, design § Commands): a definition a config
;;; gives a pad, and the four commands that send to, show, hide and toggle one.
;;; A pad's name is a context name. Every test binds *PADS* to its own
;;; definitions, each spawning a function that counts its calls (STD-001).

(defun pad-claim-in (name wm)
  "The claim pending under the pad NAME in WM; NIL when there is no such pad,
and none pending."
  (let ((pad (find-context wm name)))
    (and pad (orrery.wm::window-claim-by-key pad wm))))

(test define-pad-fills-pads-and-replaces-the-definition-of-a-name
  ;; EX-1: one definition per pad name, and a second definition of a name
  ;; replaces it rather than adding another.
  (let ((*pads* '()))
    (define-pad "term" :app-id "pad-term" :command "foot")
    (define-pad "music" :app-id "spotify" :command "spotify")
    (is (= 2 (length *pads*)) "*pads* holds ~D definitions" (length *pads*))
    (is (equal '("term" "music")
               (mapcar #'orrery.commands::pad-definition-name *pads*))
        "the definitions are not one per name, in order")
    (define-pad "term" :app-id "other-term" :command "foot")
    (is (= 2 (length *pads*)) "a second definition of one name added one")
    (let ((definition (orrery.commands::find-pad-definition "term")))
      (is (not (null definition)) "the replacement definition is missing")
      (is (funcall (orrery.commands::pad-definition-match definition)
                   (first (windows-of-app "other-term" :x)))
          "the replacement did not take the new app id"))))

(test define-pad-match-defaults-to-the-app-id-and-accepts-only-it
  ;; EX-1: without MATCH, a window joins the pad when its app id is APP-ID.
  (let ((*pads* '()))
    (define-pad "term" :app-id "pad-term" :command "foot")
    (let ((match (orrery.commands::pad-definition-match (orrery.commands::find-pad-definition "term"))))
      (is-true (funcall match (first (windows-of-app "pad-term" :a)))
               "the default match refused the definition's app id")
      (is-false (funcall match (first (windows-of-app "something-else" :b)))
                "the default match took another application's window"))))

(test define-pad-app-id-may-be-a-list-and-ignores-case
  (let ((*pads* '()))
    (define-pad "passwords" :app-id '("1password" "com.onepassword.OnePassword")
                :command "1password")
    (let ((match (orrery.commands::pad-definition-match
                  (orrery.commands::find-pad-definition "passwords"))))
      (flet ((matches-p (app-id)
               (funcall match (first (windows-of-app app-id :a)))))
        (dolist (app-id '("1password" "1Password" "com.onepassword.onepassword"))
          (is-true (matches-p app-id) "the pad refused ~S" app-id))
        (is-false (matches-p "password") "the pad took another application's window")))))

(test a-window-without-an-app-id-is-of-no-app
  ;; NIL is not the app id "nil" (DEC-287).
  (let ((window (first (windows-of-app nil :a))))
    (is-false (orrery.wm:window-of-app-p window "nil"))
    (is-false (orrery.wm:window-of-app-p window '("nil" "foot")))))

(test define-pad-box-defaults-to-the-bound-default-pad-box-at-launch
  ;; EX-1, DEC-287: a definition without a box takes *DEFAULT-PAD-BOX*, read
  ;; when it launches, so the default stays live.
  (let ((*pads* '())
        (*default-pad-box* '(1/10 1/10 4/5 4/5)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "term" :app-id "pad-term" :spawn spawn)
      (let ((wm (pad-command-wm)))
        (let ((*default-pad-box* '(0 0 1/2 1/2)))
          (run-command wm #'toggle-show-pad "term")
          (let ((claim (pad-claim-in "term" wm)))
            (is (= 1 (funcall launches)) "the toggle did not launch")
            (is (not (null claim)) "the launch left no claim")
            (is (equalp '(0 0 1/2 1/2)
                        (and claim (rect-form (orrery.wm::window-claim-box claim))))
                "the claim's box is not the *DEFAULT-PAD-BOX* at launch")))))))

(test define-pad-spawn-defaults-to-spawning-its-command
  ;; EX-1: without SPAWN, launching calls ORRERY.SESSION:SPAWN with COMMAND.
  (let ((*pads* '())
        (wm (pad-command-wm)))
    (define-pad "term" :app-id "pad-term" :command "foot --app-id pad-term")
    (let ((requests (requests-sent '((:spawn . spawn))
                                   (lambda ()
                                     (run-command wm #'toggle-show-pad "term")))))
      (is (equal '((:spawn "foot --app-id pad-term")) requests)
          "the default spawn did not call SPAWN with the command: ~S" requests))))

(test define-pad-refuses-a-definition-that-cannot-claim-or-launch
  ;; EX-1: a definition that could neither claim a window nor launch one is
  ;; refused when it is made, and stored nothing.
  (let ((*pads* '()))
    (signals error (define-pad "no-match" :command "foot"))
    (signals error (define-pad "no-launch" :app-id "pad-term"))
    (is (null *pads*) "a refused definition was stored: ~S" *pads*)))

(test show-pad-makes-a-pad-with-no-definition-and-spawns-nothing
  ;; EX-1: only launching needs a definition; SHOW-PAD finds or makes the pad.
  (let ((*pads* '())
        (wm (pad-command-wm)))
    (run-command wm #'show-pad "notes")
    (let ((pad (find-context wm "notes")))
      (is (not (null pad)) "show-pad made no pad")
      (is (eq :pad (and pad (context-role pad)))
          "the context show-pad made is not a pad")
      (is (eq pad (shown-pad wm)) "show-pad did not show the pad")
      (is (null (orrery.wm::wm-window-claims wm))
          "a pad with no definition left a claim"))))

;;; send-to-pad (EX-2): float a tile first, then move it into the pad keeping
;;; the box it was lifted with; report as UNPIN does, and never show or hide.

(defun no-box-send-wm (&rest arguments)
  "A WM for a send-to-pad refusal whose output has no area, so no tile can be
lifted: A and B tile in the current context, focused on A, with no pin or pad.
ARGUMENTS are further MAKE-PINNED-WM keywords. Return the WM and A."
  (destructuring-bind (a b) (adopted-windows :a :b)
    (values (apply #'register-windows
                   (apply #'make-pinned-wm
                          :tree (list 'share-h nil a b)
                          :focus (list a) :pinned '() :area '(0 0 0 0)
                          arguments)
                   (list a b))
            a)))

(test send-to-pad-floats-a-focused-base-tile-into-a-hidden-pad
  ;; EX-2: the tile is floated in the base, moved into the pad as a float, and
  ;; is no longer drawn; the shown pad, NIL, is unchanged.
  (with-zero-style
    (let ((*pads* '()) (wm (pad-command-wm)))
      (let ((cell (presented-cell wm))
            (window (window-in wm :a)))
        (arranged wm)
        (let ((drawn (rendered wm)))
          (is (drawn-p drawn window) "fixture: the tile is not drawn")
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
            (is (= 1 (length warnings))
                "send-to-pad did not report the move once: ~S" warnings)
            (is (eq :moved outcome) "send-to-pad answered ~S, not :moved" outcome))
          (let ((pad (find-context wm "notes")))
            (is (not (null pad)) "send-to-pad made no pad")
            (is (and pad (floating-in-p wm pad window))
                "the window does not float in the pad")
            (is (and pad (floating-box-form wm pad window))
                "the window was not lifted with a box")
            (is (not (cell-holds-window-p cell window))
                "the window is still in the base cell")
            (is (null (shown-pad wm)) "send-to-pad showed a pad")
            (arranged wm)
            (is (hidden-p (rendered wm) window)
                "the window in a hidden pad is still drawn")))))))

(test send-to-pad-of-a-window-the-pad-also-holds-answers-detached
  ;; EX-2, DEC-255: the pad already holds the window, so the send detaches it
  ;; from the source and says so.
  (with-zero-style
    (let ((*pads* '()))
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                                :pads (floats-in-box a) :area '(0 0 100 100)))
               (pad (find-context wm "pad"))
               (cell (presented-cell wm)))
          (take-focus (wm-seat wm) a wm)
          (is (eq a (nth-value 0 (keyboard-focus (wm-seat wm) wm)))
              "fixture: the tile is not focused")
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'send-to-pad "pad")))
            (is (= 1 (length warnings))
                "send-to-pad did not report the move once: ~S" warnings)
            (is (eq :detached outcome) "send-to-pad answered ~S, not :detached"
                outcome))
          (is (floating-in-p wm pad a) "the pad no longer holds the window")
          (is (not (cell-holds-window-p cell a))
              "the source still holds the window"))))))

(test send-to-pad-to-the-shown-pad-keeps-the-window-drawn
  ;; EX-2: a window sent to the shown pad floats there and is drawn by the pad
  ;; tier.
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let ((*pads* '()))
        (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
          (take-focus seat a wm)
          (is (eq a (nth-value 0 (keyboard-focus seat wm)))
              "fixture: the tile is not focused")
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'send-to-pad "pad")))
            (is (= 1 (length warnings))
                "send-to-pad did not report the move once: ~S" warnings)
            (is (eq :moved outcome) "send-to-pad answered ~S, not :moved" outcome))
          (is (floating-in-p wm pad a) "the window does not float in the shown pad")
          (is (eq pad (shown-pad wm)) "the send changed which pad is shown")
          (arranged wm)
          (is (drawn-p (rendered wm) a)
              "the window in the shown pad is not drawn"))))))

(test sending-to-a-pad-leaves-the-floats-hidden
  (with-zero-style
    (loop for (places outcome) in '(((:tile) :moved) ((:tile :pad) :detached))
          do (multiple-value-bind (wm a x) (placed-window-wm places :hidden '(:floats :pinned))
               (run-command wm #'focus-window x)
               (is (eq x (primary-focus wm)) "fixture: keyboard")
               (multiple-value-bind (warnings answer)
                   (warnings-from (lambda () (run-command wm #'send-to-pad "pad")))
                 (is (= 1 (length warnings)) "~A: said ~S" places warnings)
                 (is (eq outcome answer) "~A: answered ~S" places answer))
               (is (equal (list (find-context wm "pad")) (window-contexts wm x)) "~A: contexts" places)
               (is (eq a (primary-focus wm)) "~A: keyboard" places)
               (is-false (tier-shown-p :floats wm) "~A: floats shown" places)
               (is-false (tier-shown-p :pinned wm) "~A: pins shown" places)))))

(test send-to-pad-refuses-a-window-closed-before-the-reap-and-changes-nothing
  ;; RV-164 F-4: the lift would mutate the source cell before MOVE-WINDOW-TO-CELL
  ;; refused, so everything is checked first. Nothing is lifted, no pad is made.
  (with-zero-style
    (let ((*pads* '()) (wm (pad-command-wm)))
      (let ((seat (wm-seat wm))
            (window (window-in wm :a)))
        (is (eq window (nth-value 0 (keyboard-focus seat wm)))
            "fixture: the tile is not focused")
        (setf (window-closed-p window) t)
        (let ((before (context-state wm))
              (selection (seat-selection seat))
              (focus (multiple-value-list (keyboard-focus seat wm))))
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
            (is (= 1 (length warnings))
                "the send did not refuse once: ~S" warnings)
            (is (null outcome) "a refused send answered ~S" outcome))
          (is (equal before (context-state wm)) "the refused send changed the WM")
          (is (eq selection (seat-selection seat))
              "the refused send changed the seat's selection")
          (is (equal focus (multiple-value-list (keyboard-focus seat wm)))
              "the refused send moved the keyboard")
          (is (null (find-context wm "notes"))
              "a refused send made the pad"))))))

(test send-to-pad-refuses-a-tile-no-box-can-be-lifted-for
  ;; RV-164 F-4, RV-166 F-2: an output with no area gives the tile no box, so
  ;; the lift changes nothing and the send is refused rather than going on to
  ;; a move that would refuse a tile, or detach it.
  (with-zero-style
    (multiple-value-bind (wm a) (no-box-send-wm)
      (let* ((*pads* '())
             (tree (proxy-form wm))
             (overlays (wm-overlays wm)))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
          (is (= 1 (length warnings)) "the send was not refused once: ~S" warnings)
          (is (null outcome) "a refused send answered ~S" outcome))
        (is (equal tree (proxy-form wm)) "the refused send changed the tree")
        (is (not (floating-in-p wm (current-context wm) a))
            "the refused send floated the tile")
        (is (null (find-context wm "notes"))
            "a refused send made the pad")
        (is (equal overlays (wm-overlays wm))
            "a refused send changed the overlays")
        (let ((pad (find-context wm "notes")))
          (is-false (and pad (cell-holds-window-p (cell-of wm pad) a))
                    "the refused send put the tile in the pad"))))))

(test send-to-pad-refuses-a-workspaces-name-as-a-pad-name
  ;; RV-167 F-11: the pad name is checked before the lift is planned, so a
  ;; workspace's name is refused with ensure-pad's message rather than the
  ;; lift's, and nothing changes.
  (with-zero-style
    (multiple-value-bind (wm a) (no-box-send-wm :contexts '((:name "notes")))
      (let* ((*pads* '())
             (notes (find-context wm "notes"))
             (cell (presented-cell wm))
             (tree (proxy-form wm))
             (contexts (all-contexts wm))
             (overlays (wm-overlays wm)))
        (is (eq :sequence (context-role notes))
            "fixture: the name does not belong to a sequence context")
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
          (is (= 1 (length warnings)) "the send was not refused once: ~S" warnings)
          (is (and warnings (search "not a pad" (first warnings)))
              "the refusal is not the pad-name refusal: ~S" warnings)
          (is (null outcome) "a refused send answered ~S" outcome))
        (is (equal tree (proxy-form wm)) "the refused send changed the tree")
        (is (eq cell (presented-cell wm)) "the refused send changed the cell")
        (is (member a (tree-windows (cell-tree cell)))
            "the refused send stopped the tile tiling")
        (is (not (floating-in-p wm (current-context wm) a))
            "the refused send floated the tile")
        (is (equal contexts (all-contexts wm)) "a refused send added a context")
        (is (equal overlays (wm-overlays wm))
            "a refused send changed the overlays")))))

;;; Sending a selection to a pad, and carrying it there (SL-045 PHASE-05). The helpers of
;;; t/tier-visibility.lisp and t/floating-containers.lisp, which load later, serve here: a
;;; function is read when a test runs, a parameter when its body is compiled, so the tables
;;; (*TILED-SELECTIONS*, *FLOAT-PARTS*) must come from a file that loads first.

(defun hiding-pad (wm)
  "WM, whose pad \"pad\" is hidden."
  (setf (pad-shown-p wm) nil)
  wm)

(defun pad-wm (tree &rest pin-wm-options)
  "A PIN-WM of PIN-WM-OPTIONS, whose pad \"pad\" is hidden too."
  (hiding-pad (apply #'pin-wm tree pin-wm-options)))

(defun carrying-wm (kind &key pads (history '((:base :a))))
  "A hidden-pad WM, PADS and HISTORY as for PAD-WM, whose first seat has selected KIND: a run
\(:RUN) or the container (:CONTAINER) of a and b, a floating container of them (:GROUP), or
only the window a (:TILE)."
  (ecase kind
    (:run (select-tiles (pad-wm '(share-h () :a :b :c :x) :pads pads :history history) 2))
    (:container (select-tiles (pad-wm '(share-h () (share-v () :a :b) :c :x)
                                      :pads pads :history history)
                              :container))
    (:tile (pad-wm '(share-h () :a :b) :pads pads :history history))
    (:group (select-group (hiding-pad (group-command-wm :pads pads :histories (list history)))
                          :container))))

(defun sent (wm command name)
  "The warnings and the answer of COMMAND, 'SEND-TO-PAD or 'CARRY-TO-PAD, given the pad NAME,
run by WM's first seat."
  (warnings-from (lambda () (run-command wm command name))))

(defun pad-floats (wm name)
  "The floating literal of the pad NAME of WM."
  (context-floats wm (find-context wm name)))

(defun pad-float (wm name window)
  "The item that floats the window WINDOW, a name, in the pad NAME of WM."
  (child-item (holding-entry (cell-floating (cell-of wm name))
                             (called wm window))))

(defun is-summoned (wm name focus label)
  "Check that WM shows the pad NAME, that its first seat's keyboard is on the window FOCUS, a
name, in that pad, and that the summoner is recorded as so."
  (let* ((seat (wm-seat wm))
         (pad (find-context wm name))
         (window (called wm focus))
         (cell (cell-of wm pad)))
    (is (eq pad (shown-pad wm)) "~A: the pad is not shown" label)
    (is (equal (list window cell) (multiple-value-list (keyboard-focus seat wm)))
        "~A: the keyboard" label)
    (is (equal (list seat window cell) (summoner-of wm)) "~A: the summoner" label)))

(defun is-refused-to-pad (wm command name message label)
  "Check that COMMAND, given the pad NAME, refuses on WM with MESSAGE and changes nothing: it
shows no pad, makes none called \"new\", and leaves the summoner as it was."
  (let ((summoner (summoner-of wm))
        (shown (shown-pad wm)))
    (is-refused-whole wm message (lambda () (run-command wm command name)) label)
    (is (null (find-context wm "new")) "~A: made a pad" label)
    (is (eq shown (shown-pad wm)) "~A: changed the shown pad" label)
    (is (equal summoner (summoner-of wm)) "~A: the summoner" label)))

(defparameter *part-of-a-float-refusal*
  (concatenate 'string "orrery: only a whole floating container, or one window of it, can "
               "change context; nothing moved.")
  "What a send or a move of part of a floating container says.")

(test send-to-pad-sends-tiles-as-one-float
  (let ((*pads* '()))
    (loop for (label tree how selected float left) in *tiled-selections*
          do (dolist (name '("pad" "notes"))
               (let ((wm (select-tiles (pad-wm tree) how))
                     (twin (select-tiles (pad-wm tree) how))
                     (label (format nil "~A, ~S" label name)))
                 (is (equal selected (selected-names wm)) "fixture: ~A" label)
                 (run-command twin #'toggle-floating)
                 (is-true (floating-box-form twin (current-context twin) (called twin :a))
                          "fixture: ~A: no box" label)
                 (is (eq :moved (nth-value 1 (sent wm 'send-to-pad name)))
                     "~A: not moved" label)
                 (is (equal (list (list float)) (pad-floats wm name)) "~A: floated" label)
                 (is (equal (floated-in twin :base) (pad-floats wm name)) "~A: rule" label)
                 (is (equal (floating-box-form twin (current-context twin) (called twin :a))
                            (floating-box-form wm name (called wm :a)))
                     "~A: box" label)
                 (is (equal left (proxy-form wm)) "~A: left" label)
                 (is (null (floated-in wm :base)) "~A: floats" label)
                 (is-false (pad-shown-p wm) "~A: pad shown" label)
                 (multiple-value-bind (window where) (keyboard-focus (wm-seat wm) wm)
                   (if (tree-windows (cell-tree (presented-cell wm)))
                       (is (eq (presented-cell wm) where) "~A: keyboard" label)
                       (is (null window) "~A: keyboard" label)))))))
  ;; The keyboard is on b; the shown pins hold a, the first of the run, as well. Both leave
  ;; the tiles, and a stays pinned.
  (let ((*pads* '())
        (wm (pad-wm '(share-h () :a :b :x) :pins '(:a) :history '((:base :b)))))
    (setf (tier-shown-p :pinned wm) t)
    (run-command (started wm) #'span-backward)
    (is (equal '(:a :b) (selected-names wm)) "fixture: a run of a and b")
    (is (equal '(:b) (keyboards wm)) "fixture: the keyboard is not on b")
    (is (eq (place-cell wm :pins) (showing-cell (called wm :a) wm)) "fixture: a is not pinned")
    (is (eq :moved (nth-value 1 (sent wm 'send-to-pad "notes"))))
    (is (equal '(((share-h () :a :b))) (pad-floats wm "notes")))
    (is (equal '(share-h () :x) (proxy-form wm)))
    (is (equal '((:a)) (floated-in wm :pins)))))

(test send-to-pad-sends-a-floating-container-whole
  (let ((*pads* '()))
    (loop for (label name hidden-p) in '(("a hidden pad" "pad" t) ("the shown pad" "pad" nil)
                                         ("a new pad" "notes" nil))
          do (dolist (how '(:container :run))
               (let ((wm (group-command-wm))
                     (label (format nil "~A, ~S" label how)))
                 (when hidden-p (hiding-pad wm))
                 (select-group wm how)
                 (let ((shown (shown-pad wm)))
                   (is (eq :moved (nth-value 1 (sent wm 'send-to-pad name)))
                       "~A: not moved" label)
                   (is (eq shown (shown-pad wm)) "~A: shown pad" label))
                 (is (equal '(((share-h () (:a 2) :b))) (pad-floats wm name))
                     "~A: the form" label)
                 (is (equal *travel-box* (floating-box-form wm name (called wm :b)))
                     "~A: box" label)
                 (is (null (floated-in wm :base)) "~A: floats" label))))))

(test send-to-pad-of-a-root-makes-no-pad
  (let ((*pads* '()))
    (with-drag-session
      (dolist (command '(send-to-pad carry-to-pad))
        (loop for (label make) in `(("a context's root"
                                     ,(lambda () (select-up (pad-wm '(share-h () :a :b :x)) 3)))
                                    ("a whole embed"
                                     ,(lambda () (select-up (drawn-host-wm :focus '(a y)) 1))))
              do (let* ((wm (funcall make))
                        (label (format nil "~A, ~(~A~)" label command))
                        (before (list (stored-state wm) (context-state wm)
                                      (seat-selection (wm-seat wm)))))
                   (is (null (run-command wm #'orrery.commands::movable-run))
                       "fixture: ~A: something can move" label)
                   (multiple-value-bind (warnings answer) (sent wm command "new")
                     (is (null warnings) "~A: said ~S" label warnings)
                     (is (null answer) "~A: answered ~S" label answer))
                   (is-true (equal before (list (stored-state wm) (context-state wm)
                                                (seat-selection (wm-seat wm))))
                            "~A: changed something" label)
                   (is (null (find-context wm "new")) "~A: made a pad" label)
                   (is (null (shown-pad wm)) "~A: showed a pad" label)))))))

(test send-to-pad-to-the-pad-it-is-in-is-unchanged
  (let ((*pads* '()))
    (dolist (command '(send-to-pad carry-to-pad))
      (loop for (label how) in '(("a group" :container) ("one window of a group" nil))
            do (let* ((wm (seated-wm '(((:base :x) (:pad :b :a))) :tree '(share-h () :x)
                                     :pads '((share-h () :a :b))))
                      (seat (wm-seat wm))
                      (label (format nil "~A, ~(~A~)" label command)))
                 (when how (select-group wm how))
                 (is (eq (place-cell wm :pad) (nth-value 1 (keyboard-focus seat wm)))
                     "fixture: ~A: the keyboard is not in the pad" label)
                 (is (eq (find-context wm "pad") (shown-pad wm)) "fixture: ~A: hidden" label)
                 (let ((before (list (stored-state wm) (context-state wm) (seat-selection seat)
                                     (summoner-of wm))))
                   (multiple-value-bind (warnings answer) (sent wm command "pad")
                     (is (null warnings) "~A: said ~S" label warnings)
                     (is (eq :unchanged answer) "~A: answered ~S" label answer))
                   (is-true (equal before (list (stored-state wm) (context-state wm)
                                                (seat-selection seat) (summoner-of wm)))
                            "~A: changed something" label)))))))

(test a-refused-send-to-pad-makes-no-pad
  (let ((*pads* '()))
    (flet ((refused (label wm message &optional (name "new"))
             (is-refused-to-pad wm 'send-to-pad name message label)))
      ;; one of three is closed; the pad holds all three, so that only this applies
      (loop for (name pads) in '(("new" ()) ("pad" (:a :b :c)))
            do (let ((wm (pad-wm '(share-h () :a :b :c :x) :pads pads)))
                 (select-tiles wm 3)
                 (setf (window-closed-p (called wm :b)) t)
                 (refused (format nil "a closed window, pad ~S" name) wm
                          (window-refusal wm :b :send) name)))
      (let ((wm (without-area (pad-wm '(share-h () :a :b)))))
        (refused "a tile with no box" wm (window-refusal wm :a :float)))
      (let ((wm (without-area (hiding-pad (group-command-wm)))))
        (refused "a window leaving a group with no box" wm (window-refusal wm :a :float)))
      (loop for (item . names) in '(((:minimised :b) :b)
                                    ((share-v () (:minimised :b) (:minimised :c)) :b :c))
            do (let ((wm (pad-wm `(share-h () :a ,item :x))))
                 (select-tiles wm 2)
                 (is (equal (cons :a names) (selected-names wm)) "fixture: ~S" item)
                 (refused (format nil "a run with ~S" item) wm
                          "orrery: a minimised item cannot float; nothing moved.")))
      (dolist (how '(2 :container))
        (let ((wm (without-area (pad-wm '(share-h () (share-v () :a :b) :c :x)))))
          (select-tiles wm how)
          (refused (format nil "~S with no box" how) wm
                   "orrery: the selection could not be floated; nothing moved.")))
      ;; part of a float, which the pad holds none or some of
      (loop for (float how) in *float-parts*
            do (loop for (name pads) in '(("new" ()) ("pad" (:a)))
                     do (let ((wm (hiding-pad (group-command-wm :float float :pads pads))))
                          (select-part wm how)
                          (refused (format nil "part of ~S, pad ~S" float name) wm
                                   *part-of-a-float-refusal* name))))
      (with-drag-session
        (refused "a run with an embed" (embed-in-run (drawn-host-wm :focus '(y b)))
                 "orrery: a float shows no embed; nothing moved."))
      (refused "the name of a sequence context"
               (pad-wm '(share-h () :a :b) :there '(share-h () :y))
               "orrery: \"there\" is already the name of a context that is not a pad."
               "there"))))

(test send-to-pad-only-detaches-what-the-pad-holds
  (let ((*pads* '()))
    ;; Every window is in the pad, so none arrives and no box is needed. b is minimised there.
    (flet ((detached (label wm)
             (without-area wm)
             (mark-minimised wm :pad :b)
             (multiple-value-bind (warnings answer) (sent wm 'send-to-pad "pad")
               (is (= 1 (length warnings)) "~A: said ~S" label warnings)
               (is (eq :detached answer) "~A: answered ~S" label answer))
             (is-false (pad-shown-p wm) "~A: pad shown" label)
             (is (null (suppressed-names (place-cell wm :pad))) "~A: b is minimised" label)
             (dolist (name '(:a :b))
               (is (equal (list (find-context wm "pad")) (window-contexts wm (called wm name)))
                   "~A: ~S is not in the pad alone" label name))))
      (loop for (label tree how selected nil left) in *tiled-selections*
            for wm = (pad-wm tree :pads selected)
            do (select-tiles wm how)
               (is (equal selected (selected-names wm)) "fixture: ~A" label)
               (detached label wm)
               (is (equal left (proxy-form wm)) "~A: left" label))
      (let ((wm (hiding-pad (group-command-wm :float '(share-h () :a :b) :pads '(:a :b)))))
        (select-group wm :container)
        (detached "a whole float" wm)
        (is (null (floated-in wm :base)) "a whole float: left"))
      (loop for (float how rest) in *float-parts*
            for wm = (hiding-pad (group-command-wm :float float :pads '(:a :b)))
            do (select-part wm how)
               (detached (format nil "part of ~S" float) wm)
               (is (equal rest (floated-in wm :base)) "~S: what is left" float)
               (when rest
                 (is (equal *travel-box* (floating-box-form wm (current-context wm)
                                                               (called wm :c)))
                     "~S: c is not a plain float in the box" float))))
    ;; One window, tiled and in a group, needs no box either.
    (dolist (wm (list (pad-wm '(share-h () :a :x) :pads '(:a))
                      (hiding-pad (group-command-wm :pads '(:a)))))
      (without-area wm)
      (multiple-value-bind (warnings answer) (sent wm 'send-to-pad "pad")
        (is (= 1 (length warnings)) "one window: said ~S" warnings)
        (is (eq :detached answer) "one window: answered ~S" answer))
      (is (equal (list (find-context wm "pad")) (window-contexts wm (called wm :a)))
          "one window: not in the pad alone"))
    ;; Another seat previews b in the shown pad, which a second pad holds as well. The send
    ;; takes b out of the shown pad, to show in the pins: its preview ends, which plain detach
    ;; cleanup would not do (see A-GROUP-LEAVING-OR-ENTERING-A-PAD-SETTLES-ANOTHER-SEAT).
    (let* ((group '(share-h () :a :b))
           (wm (moving-wm group :histories '(((:pad :b :a)) ((:pad :b :a)))
                                :pads (list group) :pins '(:b)))
           (b (called wm :b))
           (other (ensure-pad "other" wm)))
      (is (eq :moved (move-float-to-cell wm (wm-seat wm) (first-float wm) (cell-of wm other)
                                            (cell-of wm (place-context wm :base))))
          "fixture: the second pad holds no group")
      (let ((two (start-switching (second (wm-seats wm)) (place-cell wm :pad))))
        (select-group wm :container)
        (is (eq b (keyboard-focus two wm)) "fixture: the seat does not preview b")
        (is (eq (place-cell wm :pad) (showing-cell b wm)) "fixture: b is not shown by the pad")
        (is (eq :detached (nth-value 1 (sent wm 'send-to-pad "other"))))
        (is (eq (place-cell wm :pins) (showing-cell b wm)) "b does not show in the pins")
        (is (null (seat-switch two)) "the preview of b outlived its place in the pad")))))

(test send-to-pad-names-what-arrived
  ;; each row: how the WM is made and its selection, the pad, what is said once the command's
  ;; own name is put before it, and from the WM the arguments of that
  (let ((*pads* '()))
    (flet ((id (wm name) (window-id (called wm name)))
           (container-of-a (wm name)
             (let ((item (pad-float wm name :a)))
               (and (container-p item) (container-id item)))))
      (let ((rows `(("one tile" ,(lambda () (pad-wm '(share-h () :a :b))) "notes"
                     "moved window ~A into pad \"notes\"." ,(lambda (wm) (list (id wm :a))))
                    ("one window leaving a group" ,(lambda () (hiding-pad (group-command-wm)))
                     "notes" "moved window ~A into pad \"notes\"."
                     ,(lambda (wm) (list (id wm :a))))
                    ("a container of three"
                     ,(lambda ()
                        (select-tiles (pad-wm '(share-h () (share-v () :a :b :c) :x))
                                      :container))
                     "notes" "moved container ~A (3 windows) into pad \"notes\"."
                     ,(lambda (wm) (list (container-of-a wm "notes"))))
                    ("a partial overlap"
                     ,(lambda ()
                        (select-tiles (pad-wm '(share-h () :a :b :c :x) :pads '(:b)) 3))
                     "pad" "moved container ~A (2 windows) into pad \"pad\"."
                     ,(lambda (wm) (list (container-of-a wm "pad"))))
                    ("all three held"
                     ,(lambda ()
                        (select-tiles (pad-wm '(share-h () :a :b :c :x) :pads '(:a :b :c)) 3))
                     "pad" "pad \"pad\" already held the 3 windows; only detached them."
                     ,(constantly '()))
                    ("one held" ,(lambda () (pad-wm '(share-h () :a :b) :pads '(:a))) "pad"
                     "pad \"pad\" already held window ~A; only detached it."
                     ,(lambda (wm) (list (id wm :a)))))))
        (dolist (command '(send-to-pad carry-to-pad))
          (loop for (label make name control arguments) in rows
                do (let* ((wm (funcall make))
                          (warnings (sent wm command name)))
                     (is (equal (list (format nil "~(~A~): ~?" command control
                                              (funcall arguments wm)))
                                warnings)
                         "~A, ~(~A~): said ~S" label command warnings))))))))

(test carry-to-pad-shows-the-pad-and-keeps-the-keyboard-and-the-group
  (let ((*pads* '()))
    (flet ((carried (label wm name names &optional (focus :a))
             (is (eq :moved (nth-value 1 (sent wm 'carry-to-pad name))) "~A: not moved" label)
             (is-summoned wm name focus label)
             (if names
                 (progn
                   (is (equal names (selected-names wm)) "~A: selected" label)
                   (is (eq (pad-float wm name :a)
                           (call-with-selection #'outlined-container (wm-seat wm)
                                                (cell-of wm name)))
                       "~A: the group is not outlined" label))
                 (is (null (seat-selection (wm-seat wm))) "~A: selected" label))))
      ;; the pad last used p, and the seat a
      (loop for (label kind names) in '(("a tiled run" :run (:a :b))
                                        ("a tiled container" :container (:a :b))
                                        ("a floating container" :group (:a :b))
                                        ("one tile" :tile ()))
            do (dolist (name '("pad" "notes"))
                 (let ((wm (carrying-wm kind :pads '(:p) :history '((:pad :p) (:base :a)))))
                   (when (equal name "pad")
                     (is (eq (called wm :p) (seat-focus (wm-seat wm) (place-cell wm :pad) wm))
                         "fixture: ~A: the seat did not last use p" label))
                   (carried (format nil "~A, ~S" label name) wm name names))))
      ;; the focus is on the last of the run
      (dolist (name '("pad" "notes"))
        (let ((wm (pad-wm '(share-h () :a :b :c :x) :pads '(:p)
                                                     :history '((:pad :p) (:base :b)))))
          (run-command (started wm) #'span-backward)
          (is (equal '(:a :b) (selected-names wm)) "fixture: a run of a and b")
          (is (equal '(:b) (keyboards wm)) "fixture: the keyboard is not on b")
          (carried (format nil "a run focused on its last, ~S" name) wm name '(:a :b) :b)))
      ;; from the shown pad
      (let ((wm (seated-wm '(((:base :x) (:pad :b :a))) :tree '(share-h () :x)
                           :pads '((share-h () :a :b)))))
        (select-group wm :container)
        (carried "from the shown pad" wm "notes" '(:a :b)))
      ;; from the pins, while another seat stays where it is
      (let ((wm (hiding-pad (seated-wm '(((:base :x) (:pins :b :a)) ((:base :x)))
                                       :tree '(share-h () :x) :pins '((share-h () :a :b))))))
        (select-group wm :container)
        (carried "from the pins" wm "notes" '(:a :b))
        (is (null (floated-in wm :pins)) "from the pins: still pinned")
        (is (equal '(:a :x) (keyboards wm)) "from the pins: the other seat"))
      ;; from the home of an embed
      (with-drag-session
        (let ((wm (drawn-host-wm :home '(share-v () x y z) :focus '(a x))))
          (run-command (started wm) #'span-forward)
          (is (eq :moved (nth-value 1 (sent wm 'carry-to-pad "notes"))) "from an embed: not moved")
          (is-summoned wm "notes" 'x "from an embed")
          (is (equal '(((share-v () x y))) (pad-floats wm "notes")) "from an embed: floated")
          (is (equal '(x y) (selected-names wm)) "from an embed: selected"))))))

(test carry-to-pad-of-what-the-pad-holds-outlines-nothing
  (let ((*pads* '()))
    (loop for (label kind pads minimised)
            in '(("a tiled run" :run (:a :b) ())
                 ("a tiled container" :container (:a :b) ())
                 ("a whole float" :group (:a :b) ())
                 ("one tile" :tile (:a) ())
                 ("a run held in one group with p" :run ((share-h () :a :b :p)) ())
                 ("a window minimised in the pad" :tile (:a) (:a)))
          do (let ((wm (carrying-wm kind :pads pads)))
               (dolist (name minimised)
                 (mark-minimised wm :pad name))
               (is (eq :detached (nth-value 1 (sent wm 'carry-to-pad "pad")))
                   "~A: not detached" label)
               (is-summoned wm "pad" :a label)
               (is (null (seat-selection (wm-seat wm))) "~A: selected" label)
               (is (null (suppressed-names (place-cell wm :pad))) "~A: minimised" label)))
    ;; The pad holds the focused window, and only the rest arrives.
    (let ((wm (carrying-wm :run :pads '(:a))))
      (is (eq :moved (nth-value 1 (sent wm 'carry-to-pad "pad"))) "a partial overlap: not moved")
      (is-summoned wm "pad" :a "a partial overlap")
      (is (null (seat-selection (wm-seat wm))) "a partial overlap: selected"))))

(test a-refused-carry-to-pad-makes-and-shows-no-pad
  (let ((*pads* '()))
    (flet ((refused (label wm message &optional (name "new"))
             (is-refused-to-pad wm 'carry-to-pad name message label)))
      (dolist (name '("new" "pad"))
        (let ((wm (carrying-wm :run :pads '(:p))))
          (setf (window-closed-p (called wm :b)) t)
          (refused (format nil "a closed window, pad ~S" name) wm
                   (window-refusal wm :b :send) name)))
      (let ((wm (without-area (carrying-wm :tile))))
        (refused "a tile with no box" wm (window-refusal wm :a :float)))
      (loop for (float how) in *float-parts*
            do (let ((wm (hiding-pad (group-command-wm :float float))))
                 (select-part wm how)
                 (refused (format nil "part of ~S" float) wm *part-of-a-float-refusal*)))
      (refused "the name of a sequence context"
               (pad-wm '(share-h () :a :b) :there '(share-h () :y))
               "orrery: \"there\" is already the name of a context that is not a pad."
               "there"))))

(test a-late-window-takes-the-keyboard-from-a-carried-one-only
  ;; The pad "term" is launched and hidden, its claim still pending; then a group, or a tile,
  ;; is carried there. Each row: what is carried, the window the user moves the keyboard to
  ;; before the late one arrives, and who has the keyboard once it has.
  (let ((*pads* '()))
    (loop for (label kind moved-to has) in '(("a group" :group nil :late)
                                             ("a group, the keyboard moved in the base"
                                              :group :x :x)
                                             ("a group, the keyboard moved in the group"
                                              :group :b :b)
                                             ("one tile" :tile nil :late)
                                             ("one tile, the keyboard moved in the base"
                                              :tile :x :x))
          do (multiple-value-bind (spawn launches) (recording-spawn)
               (define-pad "term" :app-id "term-app" :box '(1/8 1/8 3/4 3/4) :spawn spawn)
               (let* ((wm (if (eq kind :group)
                              (hiding-pad (group-command-wm))
                              (pad-wm '(share-h () :a :x))))
                      (seat (wm-seat wm)))
                 (run-command wm #'show-pad "term")
                 (run-command wm #'hide-pad)
                 (let ((pad (find-context wm "term")))
                   (is (= 1 (funcall launches)) "fixture: ~A: not launched" label)
                   (is-true (orrery.wm:window-claim-pending-p pad wm)
                            "fixture: ~A: no claim is pending" label)
                   (when (eq kind :group)
                     (select-group wm :container))
                   (is (eq :moved (nth-value 1 (sent wm 'carry-to-pad "term")))
                       "~A: not moved" label)
                   (is-summoned wm "term" :a label)
                   (when moved-to
                     (run-command wm #'focus-window (called wm moved-to)))
                   (let ((late (arriving-window wm "term-app")))
                     (adopt-windows wm)
                     (is (floating-in-p wm pad late)
                         "~A: the late window did not join" label)
                     (is (eq (if (eq has :late) late (called wm has))
                             (keyboard-focus seat wm))
                         "~A: the keyboard" label))))))))

;;; show-pad, hide-pad and toggle-show-pad (EX-3).

(test hide-pad-hides-the-shown-pad-and-keeps-it-current
  ;; EX-3: the pad stays current, hidden, and keeps its window.
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let ((*pads* '()))
      (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
        (declare (ignore seat))
        (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (run-command wm #'hide-pad)))
          (declare (ignore outcome))
          (is (null warnings) "hide-pad warned: ~S" warnings))
        (is (null (shown-pad wm)) "the pad is still shown")
        (is (eq pad (current-pad-of wm)) "the hidden pad is no longer current")
        (is (floating-in-p wm pad p) "hiding the pad took its window away")))))

(test hide-pad-command-clears-the-seats-pad-pointer-and-the-summoner
  ;; RV-167 F-10: hiding through the command settles departures and forgets the
  ;; summon, so a later arrival takes no keyboard.
  (destructuring-bind (a p) (adopted-windows :a :p)
    (let ((*pads* '()))
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned '() :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (seat (wm-seat wm)))
        (summon-pad pad seat wm)
        (take-focus seat p wm)
        (is (eq (cell-of wm pad) (seat-stored-cell seat))
            "fixture: the shown pad did not take the keyboard")
        (is (equal (list seat p (cell-of wm pad)) (summoner-of wm))
            "fixture: the summon recorded no summoner")
        (run-command wm #'hide-pad)
        (is (null (seat-stored-cell seat))
            "the hide command left the seat's pointer on the pad")
        (is (null (summoner-of wm))
            "the hide command kept a summon for a late window")))))

(test hide-pad-command-discards-a-seats-pad-preview
  ;; RV-167 F-10: hiding through the command ends a seat's live preview of a
  ;; window in the shown pad, so no switch outlives the pad it previewed.
  (destructuring-bind (p q) (adopted-windows :p :q)
    (let ((*pads* '()))
      (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p q)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (cell (cell-of wm pad))
             (seat (wm-seat wm)))
        (summon-pad pad seat wm)
        (focus-in-order seat cell (list p q))
        (start-switching seat cell)
        (is (eq cell (seat-stored-cell seat))
            "fixture: the shown pad did not take the keyboard")
        (is (eq p (primary-focus wm))
            "fixture: the switch does not preview a window of the shown pad")
        (is (not (null (seat-switch seat))) "fixture: no switch is pending")
        (run-command wm #'hide-pad)
        (is (null (seat-switch seat))
            "the hide command kept a preview of the pad's window")))))

(test hide-pad-with-no-pad-shown-does-nothing-and-says-nothing
  ;; EX-3: nothing shown, nothing done, no word about it.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (is (null (shown-pad wm)) "fixture: a pad is shown")
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda () (run-command wm #'hide-pad)))
      (declare (ignore outcome))
      (is (null warnings) "hide-pad warned with no pad shown: ~S" warnings))
    (is (null (shown-pad wm)) "hide-pad showed a pad")))

(test hiding-a-pad-goes-through-hide-tier
  ;; EX-4, VT-4: hide-pad is the pad tier's hide, with its departures.
  (destructuring-bind (f p) (adopted-windows :f :p)
    (let* ((wm (make-pad-wm :floating (floats-in-box f)
                            :pinned (floats-in-box p)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad")))
      (summon-pad pad (wm-seat wm) wm)
      (is-true (tier-shown-p :pad wm) "fixture: the pad is hidden")
      (is (null (run-command wm #'hide-pad)) "hide-pad answered not NIL")
      (is-false (tier-shown-p :pad wm) "the :pad tier is still shown")
      (is-true (tier-shown-p :floats wm) "the floats were hidden")
      (is-true (tier-shown-p :pinned wm) "the pins were hidden")))
  (destructuring-bind (q r) (adopted-windows :q :r)
    (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box q r)
                            :area '(0 0 100 100)))
           (pad (find-context wm "pad")))
      (summon-pad pad (wm-seat wm) wm)
      (setf (tier-shown-p :pad wm) nil)
      (let ((switch (start-pad-switch wm (list q r))))
        (is-true switch "fixture: no switch")
        (run-command wm #'hide-pad)
        (is (eq switch (seat-switch (wm-seat wm)))
            "hide-pad ended a hidden pad's switch")))))

(test toggle-show-pad-shows-another-pad-and-hides-the-shown-one
  ;; EX-3, DEC-289: with A shown, toggling B shows B; A is hidden, not emptied.
  (destructuring-bind (p) (adopted-windows :p)
    (let ((*pads* '()))
      (multiple-value-bind (wm pad seat) (base-pad-wm nil (list p))
        (declare (ignore seat))
        (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
        (run-command wm #'toggle-show-pad "other")
        (let ((other (find-context wm "other")))
          (is (not (null other)) "the toggle made no pad")
          (is (eq other (shown-pad wm)) "the toggle did not show the other pad")
          (is (not (eq pad (shown-pad wm))) "the first pad is still shown")
          (is (floating-in-p wm pad p) "the hidden pad lost its window"))))))

(test show-pad-of-a-defined-pad-that-is-not-empty-spawns-nothing
  ;; EX-3: only an empty pad launches.
  (destructuring-bind (p) (adopted-windows :p)
    (let ((*pads* '()))
      (multiple-value-bind (spawn launches) (recording-spawn)
        (define-pad "pad" :app-id "pad-float" :spawn spawn)
        (multiple-value-bind (wm pad seat) (base-pad-wm nil (list p))
          (declare (ignore seat))
          (setf (pad-shown-p wm) nil)
          (is (null (shown-pad wm)) "fixture: the pad is shown")
          (run-command wm #'show-pad "pad")
          (is (eq pad (shown-pad wm)) "show-pad did not show the pad")
          (is (= 0 (funcall launches))
              "show-pad launched into a pad that is not empty")
          (is (null (orrery.wm::wm-window-claims wm))
              "show-pad left a claim for a pad that is not empty"))))))

(test toggle-show-pad-of-a-pad-whose-only-float-closed-before-the-reap-launches
  ;; RV-167 F-5: a closed float the pad still holds is no window a launch would
  ;; disturb, so the pad is empty and showing launches once.
  (destructuring-bind (p) (adopted-windows :p)
    (let ((*pads* '()))
      (multiple-value-bind (spawn launches) (recording-spawn)
        (define-pad "pad" :app-id "pad-float" :spawn spawn)
        (multiple-value-bind (wm pad seat) (base-pad-wm nil (list p))
          (declare (ignore seat))
          (setf (pad-shown-p wm) nil)
          (is (null (shown-pad wm)) "fixture: the pad is shown")
          (setf (window-closed-p p) t)
          (is (member p (cell-windows (cell-of wm pad)))
              "fixture: marking the float closed removed its occurrence")
          (run-command wm #'toggle-show-pad "pad")
          (is (= 1 (funcall launches))
              "showing the pad did not launch into an empty pad (~D launches)"
              (funcall launches))
          (is (orrery.wm:window-claim-pending-p pad wm)
              "the launch left no claim pending"))))))

(test a-launch-into-a-pad-leaves-the-floats-hidden
  (let ((*pads* '()) (wm (pad-command-wm)))
    (define-pad "term" :app-id "pad-term" :spawn (constantly nil))
    (setf (tier-shown-p :floats wm) nil
          (tier-shown-p :pinned wm) nil)
    (run-command wm #'show-pad "term")
    (let ((window (arriving-window wm "pad-term")))
      (adopt-windows wm)
      (is (eq (cell-of wm "term") (showing-cell window wm))
          "the arrival is not in view in its pad")
      (is-false (tier-shown-p :floats wm) "floats shown")
      (is-false (tier-shown-p :pinned wm) "pins shown"))))

(test toggle-show-pad-of-a-pad-whose-spawn-signals-re-signals-and-leaves-no-claim
  ;; EX-3, DEC-287: the spawn's error is the toggle's, and the pad is not left
  ;; waiting for a window no launch will bring.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (define-pad "term" :app-id "pad-term"
                :spawn (lambda () (error "orrery test: the launch failed")))
    (signals error (run-command wm #'toggle-show-pad "term"))
    (let ((pad (find-context wm "term")))
      (is (not (null pad)) "the failed launch left no pad")
      (is-false (orrery.wm:window-claim-pending-p pad wm)
                "a failed launch left the pad's claim pending")
      (is (null (orrery.wm::wm-window-claims wm))
          "a failed launch left a claim in the WM"))))

(define-condition test-serious (serious-condition) ()
  (:documentation "A serious-condition that is not an error, for a spawn that
unwinds abnormally without signalling an error."))

(test toggle-show-pad-of-a-pad-whose-spawn-signals-a-serious-condition-leaves-no-claim
  ;; RV-167 F-8: a spawn that unwinds with a serious-condition outside error
  ;; still drops the claim, and the next toggle launches again.
  (let ((*pads* '()))
    (let ((calls 0))
      (define-pad "term" :app-id "pad-term"
                  :spawn (lambda ()
                           (incf calls)
                           (when (= calls 1)
                             (error (make-condition 'test-serious)))))
      (let ((wm (pad-command-wm)))
        (signals test-serious (run-command wm #'toggle-show-pad "term"))
        (let ((pad (find-context wm "term")))
          (is (not (null pad)) "the failed launch left no pad")
          (is-false (orrery.wm:window-claim-pending-p pad wm)
                    "a serious-condition launch left the pad's claim pending")
          (is (null (orrery.wm::wm-window-claims wm))
              "a serious-condition launch left a claim in the WM"))
        (run-command wm #'toggle-show-pad "term")
        (is (eq (find-context wm "term") (shown-pad wm))
            "the retrying toggle hid the pad")
        (is (= 2 calls) "the next showing toggle did not launch again (calls: ~D)"
            calls)
        (is (orrery.wm:window-claim-pending-p (find-context wm "term") wm)
            "the second launch left no claim pending")))))

(test a-launch-in-a-failing-unit-leaves-no-claim-and-the-next-show-launches-again
  ;; PHASE-05 EX-2, DEC-287: the spawn callback runs inside the unit; its failure
  ;; drops the claim at once (the launch's own unwind) and the unit's rollback puts
  ;; back the pad; the next showing launches again.
  (let ((*pads* '())
        (calls 0)
        (scope-seen nil))
    (define-pad "term" :app-id "pad-term"
                :spawn (lambda ()
                         (incf calls)
                         (setf scope-seen (and *scope* t))
                         (when (= calls 1) (error "orrery test: the launch failed"))))
    (let ((wm (pad-command-wm)))
      (flet ((toggle-in-a-unit ()
               (reported-text
                (lambda ()
                  (run-command wm #'call-unit "a toggle"
                               (lambda () (toggle-show-pad "term")))))))
        (is (= 1 (length (toggle-in-a-unit))) "the failed launch was not reported once")
        (is-true scope-seen "the spawn ran outside the unit")
        (is (null (orrery.wm::wm-window-claims wm)) "a failed launch left a claim")
        (is (null (find-context wm "term")) "the rolled-back unit left its pad")
        (is (null (toggle-in-a-unit)))
        (is (= 2 calls) "the next showing did not launch again")
        (is (orrery.wm:window-claim-pending-p (find-context wm "term") wm)
            "the second launch left no claim pending")))))

;;; REQ-017 (EX-4): toggling a scratchpad spawns it when absent, hides it when
;;; shown, and shows it wherever the user is.

(test toggle-show-pad-launches-an-empty-pad-and-the-arrival-floats-focused-at-its-box
  ;; REQ-017 (1): toggling an empty defined pad launches once, and the window
  ;; that arrives floats at the definition's box, focused, leaving the
  ;; workspace's tree, insertion hint and stored focus alone.
  (with-zero-style
    (let ((*pads* '())
          (box '(1/8 1/8 3/4 3/4)))
      (multiple-value-bind (spawn launches) (recording-spawn)
        (define-pad "term" :app-id "pad-term" :box box :spawn spawn)
        (destructuring-bind (a b) (adopted-windows :a :b)
          (let* ((wm (pad-command-wm :windows (list a b)))
                 (cell (presented-cell wm))
                 (seat (wm-seat wm)))
            (set-hint cell a :bottom)
            (let ((tree (proxy-form wm))
                  (hint (hint-data (cell-hint cell)))
                  (base-focus (seat-focus-history seat cell)))
              (run-command wm #'toggle-show-pad "term")
              (is (= 1 (funcall launches)) "the toggle launched ~D times"
                  (funcall launches))
              (let ((pad (find-context wm "term")))
                (is (not (null pad)) "the toggle made no pad")
                (is (eq pad (shown-pad wm)) "the toggle did not show the pad")
                (is (orrery.wm:window-claim-pending-p pad wm)
                    "the launch left no claim pending")
                (let ((window (arriving-window wm "pad-term")))
                  (adopt-windows wm)
                  (is (and pad (floating-in-p wm pad window))
                      "the arrival does not float in the pad")
                  (is (equalp box (and pad (floating-box-form wm pad window)))
                      "the arrival did not take the definition's box")
                  (multiple-value-bind (focused where) (keyboard-focus seat wm)
                    (is (eq window focused)
                        "the arrival is not the summoning seat's focus")
                    (is (eq (cell-of wm pad) where)
                        "the arrival's focus is not in the pad"))
                  (is (equal tree (proxy-form wm))
                      "the launch changed the workspace's tree")
                  (is (equal hint (hint-data (cell-hint cell)))
                      "the launch took the insertion hint")
                  (is (equal base-focus (seat-focus-history seat cell))
                      "the launch changed the base's stored focus"))))))))))

(test toggle-show-pad-while-the-claim-is-pending-spawns-nothing
  ;; REQ-017 (2), EX-4: hiding and showing again while the launch waits spawns
  ;; nothing: one launch is outstanding.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "term" :app-id "pad-term" :spawn spawn)
      (run-command wm #'toggle-show-pad "term")
      (run-command wm #'toggle-show-pad "term")
      (is (null (shown-pad wm)) "fixture: the second toggle did not hide the pad")
      (run-command wm #'toggle-show-pad "term")
      (is (eq (find-context wm "term") (shown-pad wm))
          "the third toggle did not show the pad")
      (is (= 1 (funcall launches))
          "the pad launched ~D times while its claim was pending"
          (funcall launches)))))

(test toggle-show-pad-after-arrival-hides-the-window-with-no-close-request
  ;; REQ-017 (2), RV-156 F-18: hiding keeps the window, and closes nothing.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "term" :app-id "pad-term" :spawn spawn)
      (run-command wm #'toggle-show-pad "term")
      (let* ((pad (find-context wm "term"))
             (window (arriving-window wm "pad-term")))
        (adopt-windows wm)
        (is (and pad (floating-in-p wm pad window))
            "fixture: the window is not in the pad")
        (let ((requests (requests-sent
                         (list (cons :close 'request-close)
                               (cons :close 'rwm:river-window-v1-close))
                         (lambda () (run-command wm #'toggle-show-pad "term")))))
          (is (null (calls-named :close requests))
              "hiding the pad sent a close request: ~S" (calls-named :close requests)))
        (is (null (shown-pad wm)) "the second toggle did not hide the pad")
        (is (attachable-p wm window) "hiding the pad made its window unattachable")
        (is (and pad (floating-in-p wm pad window))
            "hiding the pad took its window away")
        (is (= 1 (funcall launches)) "the pad launched again after the arrival")))))

(test toggle-show-pad-shows-the-same-window-again-without-launching-again
  ;; REQ-017 (2): the pad was hidden, not closed, so showing it again finds the
  ;; same window, and the spawn is still called once.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "term" :app-id "pad-term" :spawn spawn)
      (run-command wm #'toggle-show-pad "term")
      (let* ((pad (find-context wm "term"))
             (seat (wm-seat wm))
             (window (arriving-window wm "pad-term")))
        (adopt-windows wm)
        (run-command wm #'toggle-show-pad "term")
        (is (null (shown-pad wm)) "fixture: the pad is not hidden")
        (run-command wm #'toggle-show-pad "term")
        (is (eq pad (shown-pad wm)) "the pad is not shown again")
        (is (and pad (floating-in-p wm pad window))
            "the shown pad no longer holds the window")
        (multiple-value-bind (focused where) (keyboard-focus seat wm)
          (is (eq window focused) "the shown pad's window is not focused")
          (is (and pad (eq (cell-of wm pad) where))
              "the keyboard is not in the pad"))
        (is (= 1 (funcall launches)) "the pad launched again")))))

(test toggle-show-pad-draws-the-pads-window-over-whichever-context-is-current
  ;; REQ-017 (3): the pad's window is in the pad tier, above whatever context is
  ;; current.
  (with-zero-style
    (destructuring-bind (a) (adopted-windows :a)
      (let ((*pads* '()))
        (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                                :contexts (list (list :name "web"))
                                :pads '() :area '(0 0 100 100))))
          (multiple-value-bind (spawn launches) (recording-spawn)
            (declare (ignore launches))
            (define-pad "term" :app-id "pad-term" :spawn spawn)
            (run-command wm #'toggle-show-pad "term")
            (let ((pad (find-context wm "term"))
                  (window (arriving-window wm "pad-term")))
              (adopt-windows wm)
              (run-command wm #'switch-context "web")
              (is (eq (find-context wm "web") (current-context wm))
                  "fixture: the other context is not current")
              (is (eq pad (shown-pad wm)) "the context switch hid the pad")
              (arranged wm)
              (is (drawn-p (rendered wm) window)
                  "the pad's window is not drawn over the current context"))))))))

(test toggle-show-pad-of-an-empty-shown-pad-without-a-definition-hides-it
  ;; EX-4: shown and empty but undefined, so the toggle hides it.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (let ((pad (ensure-pad "term" wm)))
      (summon-pad pad (wm-seat wm) wm)
      (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
      (is (null (cell-windows (cell-of wm pad))) "fixture: the pad is not empty")
      (run-command wm #'toggle-show-pad "term")
      (is (null (shown-pad wm)) "the toggle did not hide the empty shown pad"))))

;;; Launch failures (EX-5).

(test toggle-show-pad-with-a-bad-box-refuses-and-spawns-nothing
  ;; RV-156 F-5: the box comes from the config, so a bad one is refused before
  ;; the pad is made, summoned or launched.
  (let ((*pads* '()) (wm (pad-command-wm)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "bad" :app-id "pad-bad" :box '(0 0 0 1/2) :spawn spawn)
      (multiple-value-bind (warnings outcome)
          (warnings-from (lambda () (run-command wm #'toggle-show-pad "bad")))
        (declare (ignore outcome))
        (is (= 1 (length warnings)) "the toggle was not refused once: ~S" warnings))
      (is (= 0 (funcall launches)) "a refused toggle launched its application")
      (is (null (find-context wm "bad")) "a refused toggle made the pad")
      (is (null (shown-pad wm)) "a refused toggle showed a pad")
      (is (null (orrery.wm::wm-window-claims wm)) "a refused toggle left a claim"))))

(test toggle-show-pad-after-a-spawn-that-signals-launches-again
  ;; DEC-287: the failed launch's claim is dropped, so the retrying toggle
  ;; launches again.
  (let ((*pads* '()))
    (let ((calls 0))
      (define-pad "term" :app-id "pad-term"
                  :spawn (lambda ()
                           (incf calls)
                           (when (= calls 1)
                             (error "orrery test: the launch failed"))))
      (let ((wm (pad-command-wm)))
        (signals error (run-command wm #'toggle-show-pad "term"))
        (let ((pad (find-context wm "term")))
          (is (eq pad (shown-pad wm)) "the failed launch left the pad hidden")
          (run-command wm #'toggle-show-pad "term")
          (is (eq pad (shown-pad wm)) "the retrying toggle hid the pad")
          (is (= 2 calls) "the retrying toggle did not launch again (calls: ~D)"
              calls)
          (is (orrery.wm:window-claim-pending-p pad wm)
              "the second launch left no claim pending"))))))

(test toggle-show-pad-retry-records-the-summoners-keyboard-at-the-retry
  ;; DEC-287: the retry goes through SHOW-PAD, which re-records the summoner
  ;; from the keyboard as it is at the retry, not as it was at the first press.
  (let ((*pads* '()))
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let ((calls 0))
        (define-pad "term" :app-id "pad-term"
                    :spawn (lambda ()
                             (incf calls)
                             (when (= calls 1)
                               (error "orrery test: the launch failed"))))
        (let* ((wm (pad-command-wm :windows (list a b)))
               (seat (wm-seat wm))
               (base (presented-cell wm)))
          (is (eq a (primary-focus wm))
              "fixture: the base does not focus A")
          (signals error (run-command wm #'toggle-show-pad "term"))
          (let ((pad (find-context wm "term")))
            (is (eq pad (shown-pad wm)) "the failed launch left the pad hidden")
            (is (equal (list seat a base) (summoner-of wm))
                "fixture: the first toggle did not record the keyboard it left")
            (take-focus seat b wm)
            (run-command wm #'toggle-show-pad "term")
            (is (eq pad (shown-pad wm)) "the retrying toggle hid the pad")
            (is (= 2 calls) "the retrying toggle did not launch again (calls: ~D)"
                calls)
            (is (equal (list seat b base) (summoner-of wm))
                "the retry kept the first press's summoner instead of the retry's")))))))

(test toggle-show-pad-after-an-expired-claim-launches-again
  ;; DEC-287, EX-5: a claim that no window matched before its deadline is dead,
  ;; so the retrying toggle launches again.
  (let ((*pads* '())
        (box '(1/4 1/4 1/2 1/2)))
    (multiple-value-bind (spawn launches) (recording-spawn)
      (define-pad "term" :app-id "pad-term" :box box :spawn spawn)
      (let* ((wm (pad-command-wm))
             (pad (ensure-pad "term" wm)))
        (run-command wm #'toggle-show-pad "term")
        (is (= 1 (funcall launches)) "fixture: the first toggle did not launch")
        ;; A claim expires LIFETIME seconds after it is made, so -1 is already
        ;; past: the pad waits for a window no launch will bring.
        (orrery.wm:add-window-claim pad (app-id-p "pad-term") pad :box box
                                    :lifetime -1 :wm wm)
        (is-false (orrery.wm:window-claim-pending-p pad wm)
                  "fixture: the replacement claim is not expired")
        (run-command wm #'toggle-show-pad "term")
        (is (eq pad (shown-pad wm)) "the retrying toggle hid the pad")
        (is (= 2 (funcall launches))
            "an expired claim stopped the next toggle from launching")))))

(test a-summon-passes-a-shaded-float
  ;; each row: what the summoning seat remembers in the pad, the shaded floats,
  ;; and the float it gets; NIL leaves the keyboard in the base
  (loop for (remembered shaded expected) in '(((:f :h :g) (:g) :h)
                                              ((:f :h :g) (:g :h) :f)
                                              (() (:h) :g)
                                              (() (:h :g) :f)
                                              ((:g) (:g) :h)
                                              ((:g) (:f :g :h) nil)
                                              (() (:f :g :h) nil))
        do (dotimes (index 2)
             (let* ((history (list (cons :pad remembered) '(:base :b :a)))
                    (other '((:base :b)))
                    (wm (seated-wm (if (zerop index)
                                       (list history other)
                                       (list other history))
                                   :pads '(:f :g :h)))
                    (pad (find-context wm "pad"))
                    (seat (nth index (wm-seats wm))))
               (dolist (name shaded) (mark-minimised wm :pad name))
               (setf (pad-shown-p wm) nil)
               (summon-pad pad seat wm)
               (is (eq (or expected :a) (nth index (keyboards wm)))
                   "seat ~D, remembering ~S, with ~S shaded" index remembered shaded)
               (is (eq (place-cell wm (if expected :pad :base)) (seat-stored-cell seat)))
               (is (eq :b (nth (- 1 index) (keyboards wm))) "the other seat moved")))))

;;; A summon of a pad that holds a group (SL-045)

(test show-pad-focuses-the-first-open-window-of-a-group
  ;; each row: the pad's floats, what the seat remembers in the pad, and the window it gets
  (loop for (pads remembered expected)
          in '((((share-h () :a :b)) () :a)
               (((share-h () (:minimised :a) :b :c)) () :b)
               (((share-h () (:minimised (tabbed () :a :b)) (share-v () :c :d))) () :c)
               ((:d (share-h () :a :b)) () :a)
               (((share-h () :a :b) :d) () :d)
               ((:d (share-h () (:minimised :a) (:minimised :b))) () :d)
               (((share-h () :a (share-v () :b :c)) :d) (:d :c) :c))
        for wm = (seated-wm (list (list (cons :pad remembered) '(:base :x)))
                            :tree '(share-h () :x) :pads pads)
        for *pads* = '()
        do (run-command wm #'show-pad "pad")
           (is (equal (list expected) (keyboards wm))
               "~S, remembering ~S" pads remembered)))

(test a-wholly-minimised-group-takes-no-keyboard
  (let* ((*pads* '())
         (wm (seated-wm '(((:pad :a :b) (:base :x))) :tree '(share-h () :x)
                        :pads '((share-h () (:minimised :a) (:minimised (tabbed () :b :c))))))
         (seat (wm-seat wm)))
    (run-command wm #'show-pad "pad")
    (is (equal '(:x) (keyboards wm)))
    (is (equal (list seat (called wm :x) (place-cell wm :base)) (summoner-of wm)))))

(test a-summon-focuses-the-target-it-is-given
  ;; The seat last used a there. A target the summon cannot focus, minimised or not in the
  ;; pad, gives way to a.
  (loop for (target expected) in '((:b :b) (:d :d) (:c :a) (:x :a))
        for wm = (seated-wm '(((:pad :a) (:base :x))) :tree '(share-h () :x)
                            :pads '(:d (share-h () :a :b (:minimised :c))))
        for seat = (wm-seat wm)
        do (summon-pad (find-context wm "pad") seat wm (called wm target))
           (is (equal (list expected) (keyboards wm)) "asked for ~S" target)
           (is (equal (list seat (called wm expected) (place-cell wm :pad))
                      (summoner-of wm))
               "asked for ~S: the summoner" target)))

;;; A pad by monitor: each monitor has its current pad, whether it shows it, and its
;;; summoner (SL-058's design § Pads).

(defun two-pad-wm ()
  "A WM on two displays, DP-1 focused, whose pad \"notes\" floats :P on DP-1 and :Q on DP-2 and
whose pad \"term\" floats :R on DP-2: (values WM SEAT)."
  (destructuring-bind (p q r) (adopted-windows :p :q :r)
    (let* ((wm (register-windows (two-monitor-wm) p q r))
           (notes (ensure-pad "notes" wm))
           (term (ensure-pad "term" wm)))
      (add-floats (cell-of wm notes "DP-1") (floats-in-box p))
      (add-floats (cell-of wm notes "DP-2") (floats-in-box q))
      (add-floats (cell-of wm term "DP-2") (floats-in-box r))
      (values wm (wm-seat wm)))))

(defun summon-on (wm name connector &optional seat)
  "Summon the pad NAME of WM on the monitor on CONNECTOR, for SEAT."
  (summon-pad (find-context wm name) seat wm nil (monitor-on wm connector)))

(defun pad-slots (wm connector)
  "What the monitor of WM on CONNECTOR says of its pad: (CURRENT-PAD SHOWN SUMMONER)."
  (list (current-pad-of wm connector)
        (pad-shown-flag-of wm connector)
        (summoner-of wm connector)))

(defun stack-on (wm connector &optional pad)
  "The cells of the stack of the monitor of WM on CONNECTOR: the current context's, the
pinned one's and, with PAD, a name, that pad's."
  (list* (cell-of wm (current-context wm) connector)
         (cell-of wm (pinned-context wm) connector)
         (and pad (list (cell-of wm pad connector)))))

(defparameter *two-shown-pads* '(("a different pad on each" "term")
                                 ("the same pad on both" "notes"))
  "Rows (LABEL FAR): DP-1 shows \"notes\" and DP-2 the pad FAR.")

(test two-displays-can-each-show-a-pad-or-both-the-same-one
  (loop for (label far) in *two-shown-pads*
        do (multiple-value-bind (wm) (two-pad-wm)
             (summon-on wm far "DP-2")
             (summon-on wm "notes" "DP-1")
             (is (equal (append (stack-on wm "DP-2" far) (stack-on wm "DP-1" "notes"))
                        (shown-cells wm))
                 "~A: the shown cells" label))))

(test hiding-a-pad-hides-it-on-the-focused-display-alone
  (loop for (label far) in *two-shown-pads*
        do (loop for (way hide) in (list (list "hide-pad"
                                               (lambda (wm) (run-command wm #'hide-pad)))
                                         (list "toggle-show-pad"
                                               (lambda (wm)
                                                 (run-command wm #'toggle-show-pad "notes")))
                                         (list "the tier"
                                               (lambda (wm)
                                                 (setf (tier-shown-p :pad wm) nil))))
                 do (multiple-value-bind (wm seat) (two-pad-wm)
                      (summon-on wm far "DP-2" seat)
                      (summon-on wm "notes" "DP-1" seat)
                      (let ((near (pad-slots wm "DP-1"))
                            (other (pad-slots wm "DP-2")))
                        (is (eq (focused-monitor wm) (monitor-on wm "DP-1"))
                            "fixture: DP-1 is not focused")
                        (is (every #'identity (append near other)) "fixture: ~S ~S" near other)
                        (funcall hide wm)
                        (is (equal (list (first near) nil nil) (pad-slots wm "DP-1"))
                            "~A, ~A: the focused display" label way)
                        (is (equal other (pad-slots wm "DP-2"))
                            "~A, ~A: the other display" label way))))))

(test whether-the-pad-tier-is-shown-asks-the-focused-display-alone
  (multiple-value-bind (wm) (two-pad-wm)
    (summon-on wm "term" "DP-2")
    (is-false (tier-shown-p :pad wm) "another display's pad counts as shown")
    (summon-on wm "notes" "DP-1")
    (is-true (tier-shown-p :pad wm))))

(test a-toggle-of-the-pad-another-display-shows-shows-it-here
  (multiple-value-bind (wm) (two-pad-wm)
    (summon-on wm "term" "DP-2")
    (let ((other (pad-slots wm "DP-2")))
      (run-command wm #'toggle-show-pad "term")
      (is (equal (list (find-context wm "term") t) (subseq (pad-slots wm "DP-1") 0 2)))
      (is (equal other (pad-slots wm "DP-2"))))))

(test the-pad-dim-is-drawn-only-on-a-display-that-shows-its-pad
  (with-saved-style
    (setf *style* (test-style :pad-dim #x11223344))
    (loop for (connector x) in '(("DP-1" 0) ("DP-2" 100))
          do (multiple-value-bind (wm) (two-pad-wm)
               (summon-on wm "notes" connector)
               (arranged wm)
               (is (equal (list (list :screen x 0))
                          (mapcar #'chrome-item-origin
                                  (chrome-of-kind :pad-dim (desired-chrome-of wm))))
                   "shown on ~A" connector)))))

(test a-summon-on-a-display-that-is-not-focused-focuses-the-pads-window-there
  ;; :q floats in DP-2's cell of the pad, and tiles on the focused display too.
  (multiple-value-bind (wm seat) (two-pad-wm)
    (tile-last (cell-of wm (current-context wm) "DP-1") (called wm :q))
    (summon-on wm "notes" "DP-2" seat)
    (let ((cell (cell-of wm "notes" "DP-2"))
          (q (called wm :q)))
      (is (equal (list q cell) (multiple-value-list (keyboard-focus seat wm))))
      (is (equal (list seat q cell) (summoner-of wm "DP-2")))
      (is (null (summoner-of wm "DP-1")) "the summoner is on the other display"))))

(test a-summon-on-a-display-reads-the-pads-cell-of-that-display
  ;; A target is taken from the cell there; one only the other cell holds is not.
  (loop for (target expected) in '((:s :s) (:p :q))
        do (multiple-value-bind (wm seat) (two-pad-wm)
             (let ((s (first (adopted-windows :s))))
               (apply #'register-windows wm s (wm-windows wm))
               (add-floats (cell-of wm "notes" "DP-2") (floats-in-box s))
               ;; :q on top of :s
               (summon-on wm "notes" "DP-2" seat)
               (take-focus seat (called wm :q) wm)
               (is (eq (called wm :q) (keyboard-focus seat wm)) "fixture: not on :q")
               (summon-pad (find-context wm "notes") seat wm (called wm target)
                           (monitor-on wm "DP-2"))
               (is (eq (called wm expected) (keyboard-focus seat wm))
                   "asked for ~S" target)))))

(test a-summon-of-no-pad-on-a-display-is-refused-and-writes-nothing
  (multiple-value-bind (wm seat) (two-pad-wm)
    (let ((owned (owned-state wm)))
      (is (search "not a pad"
                  (error-text #'summon-pad (current-context wm) seat wm nil
                              (monitor-on wm "DP-2"))))
      (is (equal owned (owned-state wm))))))

(test a-restart-keeps-the-one-monitors-current-pad-and-forgets-its-pad-summoner
  (multiple-value-bind (wm pad seat) (identified-pad-wm '("a") '("p"))
    (summon-pad pad seat wm)
    (is-true (summoner-of wm) "fixture: no summoner to forget")
    (let ((new (restarted wm)))
      (is (equal (list (find-context new "term") t nil)
                 (list (current-pad-of new) (pad-shown-flag-of new) (summoner-of new)))))))

;;; A pad that travels (design § Pads): an application's pad follows the display that
;;; summons it, and any other shows each display's own cell. Every test binds *PADS* to
;;; its own definitions, over two displays.

(defmacro with-app-pad ((spawns &key (travels t)) &body body)
  "Run BODY with *PADS* holding one definition, of the pad \"app\", which matches the app id
\"app\", travels when TRAVELS is true, and counts its launches in SPAWNS."
  `(let ((*pads* '())
         (,spawns 0))
     (declare (ignorable ,spawns))
     (define-pad "app" :app-id "app" :travels ,travels :spawn (lambda () (incf ,spawns)))
     ,@body))

(defun showing (wm pad)
  "The connectors of the displays of WM that show PAD, sorted."
  (sort (loop for monitor in (wm-monitors wm)
              when (eq pad (shown-pad wm monitor))
                collect (monitor-connector monitor))
        #'string<))

(defparameter *pad-operations*
  ;; operation, travels, then: a's display (NIL: still tiled), p's display, the
  ;; displays showing the pad, the keyboard
  '((:summon      t   nil    "DP-1" ("DP-1")        (:p "DP-1"))
    (:toggle      t   nil    "DP-1" ("DP-1")        (:p "DP-1"))
    (:toggle-twice t  nil    "DP-1" ()              (:a "DP-1"))
    (:send        t   "DP-2" "DP-2" ("DP-2")        (nil "DP-1"))
    (:carry       t   "DP-1" "DP-1" ("DP-1")        (:a "DP-1"))
    (:jump-shown  t   nil    "DP-2" ("DP-2")        (:p "DP-2"))
    (:jump-hidden t   nil    "DP-1" ("DP-1")        (:p "DP-1"))
    (:summon      nil nil    "DP-2" ("DP-1" "DP-2") (:a "DP-1"))
    (:toggle      nil nil    "DP-2" ("DP-1" "DP-2") (:a "DP-1"))
    (:toggle-twice nil nil   "DP-2" ("DP-2")        (:a "DP-1"))
    (:send        nil "DP-1" "DP-2" ("DP-2")        (nil "DP-1"))
    (:carry       nil "DP-1" "DP-2" ("DP-1" "DP-2") (:a "DP-1"))
    (:jump-shown  nil nil    "DP-2" ("DP-2")        (:p "DP-2"))
    (:jump-hidden nil nil    "DP-2" ("DP-2")        (:p "DP-2"))))

(test a-pad-that-travels-comes-to-the-display-that-summons-it-and-any-other-does-not
  (loop for (operation travels a-on p-on shown keyboard) in *pad-operations*
        do (destructuring-bind (p) (adopted-windows :p)
             (with-app-pad (spawns :travels travels)
               (multiple-value-bind (wm seat pad a) (app-pad-wm :window p)
                 (unless (eq operation :jump-hidden)
                   (show-on wm pad "DP-2"))
                 (flet ((quietly (command &rest arguments)
                          (warnings-from
                           (lambda () (apply #'run-command wm command arguments)))))
                   (ecase operation
                     (:summon (quietly #'show-pad "app"))
                     (:toggle (quietly #'toggle-show-pad "app"))
                     (:toggle-twice (quietly #'toggle-show-pad "app")
                                    (quietly #'toggle-show-pad "app"))
                     (:send (quietly #'send-to-pad "app"))
                     (:carry (quietly #'carry-to-pad "app"))
                     ((:jump-shown :jump-hidden) (quietly #'focus-window p pad))))
                 (let ((label (format nil "~(~A~), travels ~A" operation travels)))
                   (is (equal a-on (pad-connector wm pad a)) "~A: where a is" label)
                   (is (equal p-on (pad-connector wm pad p)) "~A: where p is" label)
                   (is (equal shown (showing wm pad)) "~A: shown on ~S" label
                       (showing wm pad))
                   (is (equal (list (case (first keyboard) (:a a) (:p p)) (second keyboard))
                              (keyboard-on wm seat))
                       "~A: keyboard ~S" label (keyboard-on wm seat))))))))

(test pad-monitor-answers-the-focused-display-that-shows-it-then-one-that-does-then-one-holding
  (destructuring-bind (p) (adopted-windows :p)
    (multiple-value-bind (wm seat pad) (app-pad-wm)
      (declare (ignore seat))
      (let ((one (monitor-on wm "DP-1"))
            (two (monitor-on wm "DP-2")))
        (is (eq one (pad-monitor pad wm)) "an empty hidden pad is not at the focused display")
        (add-floats (cell-of wm pad "DP-2") (floats-in-box p))
        (register-windows wm p)
        (is (eq two (pad-monitor pad wm)) "not where the pad's window is")
        (show-on wm pad "DP-2")
        (orrery.wm::cell-remove-floats (cell-of wm pad "DP-2"))
        (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
        (is (eq two (pad-monitor pad wm))
            "a display that shows the pad does not beat one that holds its window")
        (show-on wm pad "DP-1")
        (is (eq one (pad-monitor pad wm)) "the focused display that shows it is not first")
        (setf (pad-shown-p wm one) nil
              (monitor-output two) nil)
        (is (eq one (pad-monitor pad wm))
            "a display that is not connected shows the pad to nobody")
        (setf (monitor-output one) nil
              (pad-shown-p wm two) t)
        (use-monitor wm two)
        (is (eq two (pad-monitor pad wm))
            "with nothing connected, not the focused display that shows it")))))

(test bring-pad-moves-every-float-here-as-it-was-and-stops-the-other-displays-showing-it
  (destructuring-bind (p q r s) (adopted-windows :p :q :r :s)
    (multiple-value-bind (wm seat pad)
        (app-pad-wm :outputs (append *two-outputs* '(("DP-3" (300 0 100 100)))))
      (let ((other (ensure-pad "other" wm))
            (here (cell-of wm pad "DP-1"))
            (there (cell-of wm pad "DP-2"))
            (third (cell-of wm pad "DP-3")))
        (add-floats there (floats-in-box (list (list 'share-h nil p q))))
        (add-floats third (floats-in-box (list r :minimised :on) s))
        (register-windows wm p q r s)
        (summon-pad pad seat wm nil (monitor-on wm "DP-2"))
        (take-focus seat p wm (monitor-on wm "DP-2"))
        (show-on wm pad "DP-3")
        (take-focus seat s wm (monitor-on wm "DP-3"))
        (take-focus seat q wm (monitor-on wm "DP-2"))
        (show-on wm other "DP-3")
        (setf (window-closed-p s) t
              (monitor-output (monitor-on wm "DP-2")) nil)
        (pad-arrival-claim pad wm)
        (let* ((floats (append (cell-floating there) (cell-floating third)))
               (claim (orrery.wm::window-claim-by-key pad wm))
               (claims (copy-list (orrery.wm::wm-window-claims wm))))
          (bring-pad pad (monitor-on wm "DP-1") wm)
          (is (equal floats (cell-floating here))
              "not the same children, boxes, marks and containers, in the order of the cells")
          (is (null (cell-floating there)) "DP-2's cell keeps a float")
          (is (null (cell-floating third)) "DP-3's cell keeps a float")
          (is (equal (list q s p) (history-windows (seat-stored-history seat) here))
              "the windows are not remembered in the order they were used")
          (is (null (history-windows (seat-stored-history seat) there))
              "the old cell is still remembered")
          (is (null (showing wm pad)) "a display still shows the pad")
          (is (eq pad (current-pad-of wm "DP-2")) "DP-2 lost its current pad")
          (is (null (summoner-of wm "DP-2")) "DP-2 keeps a summoner")
          (is (equal '("DP-3") (showing wm other)) "another pad was hidden")
          (is (eq claim (orrery.wm::window-claim-by-key pad wm)) "another claim")
          (is (equal claims (orrery.wm::wm-window-claims wm)) "the claim changed place")
          (is (eq (monitor-on wm "DP-1") (orrery.wm::window-claim-monitor claim))
              "the claim did not move"))))))

(test a-command-that-fails-after-bring-pad-puts-everything-back
  (destructuring-bind (p) (adopted-windows :p)
    (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
      (show-on wm pad "DP-2")
      (take-focus seat p wm (monitor-on wm "DP-2"))
      (pad-arrival-claim pad wm)
      (use-monitor wm (monitor-on wm "DP-1"))
      (let ((before (context-state wm))
            (owned (owned-state wm))
            (brought nil))
        (is (= 1 (length (let ((*wm* wm))
                           (run-command-in-unit
                            wm (lambda ()
                                 (bring-pad pad (monitor-on wm "DP-1") wm)
                                 (setf brought (pad-connector wm pad p))
                                 (error "the test's command failed"))))))
            "not one report")
        (is (equal "DP-1" brought) "fixture: the pad was not brought")
        (is (equal before (context-state wm)) "the WM was not put back")
        (is (equal owned (owned-state wm)) "an owned slot was not put back")))))

(defun second-summon (wm)
  "Show the pad \"app\" from DP-1, then, with DP-2 focused, show it again: a second summon."
  (run-command wm #'show-pad "app")
  (focus-monitor (first (wm-seats wm)) (monitor-on wm "DP-2") wm)
  (run-command wm #'show-pad "app"))

(test a-second-summon-from-another-display-starts-no-other-instance-of-a-pad-that-travels
  (with-app-pad (spawns)
    (multiple-value-bind (wm seat pad) (app-pad-wm)
      (declare (ignore seat))
      (second-summon wm)
      (is (= 1 spawns) "~D starts" spawns)
      (is (= 1 (length (orrery.wm::wm-window-claims wm))) "not one claim")
      (is (eq (monitor-on wm "DP-2")
              (orrery.wm::window-claim-monitor (orrery.wm::window-claim-by-key pad wm)))
          "the claim did not follow the summon"))))

(test a-second-summon-of-a-pad-that-does-not-travel-starts-another-instance
  (with-app-pad (spawns :travels nil)
    (multiple-value-bind (wm) (app-pad-wm)
      (second-summon wm)
      (is (= 2 spawns) "~D starts" spawns)
      (is (= 2 (length (orrery.wm::wm-window-claims wm))) "not two claims"))))

(test a-pad-that-does-not-travel-waits-and-gives-up-on-each-display-by-itself
  (with-app-pad (spawns :travels nil)
    (multiple-value-bind (wm seat pad) (app-pad-wm)
      (declare (ignore seat pad))
      (run-command wm #'toggle-show-pad "app")
      (run-command wm #'toggle-show-pad "app")
      (is (null (shown-pad wm)) "a toggle while the display's claim waits did not hide")
      (is (= 1 spawns) "~D starts" spawns)))
  (let ((*pads* '()))
    (define-pad "app" :app-id "app" :travels nil :spawn (lambda () (error "no start")))
    (multiple-value-bind (wm) (app-pad-wm)
      (signals error (run-command wm #'show-pad "app"))
      (is (null (orrery.wm::wm-window-claims wm)) "a failed start left its claim"))))

(test the-window-opens-where-the-pad-was-last-summoned-and-takes-no-keyboard-once-hidden
  (with-app-pad (spawns)
    (multiple-value-bind (wm seat pad a) (app-pad-wm)
      (second-summon wm)
      (run-command wm #'hide-pad)
      (focus-monitor seat (monitor-on wm "DP-1") wm)
      (focus-sent wm)
      (let ((window (arriving-window wm "app")))
        (adopt-windows wm)
        (is (equal "DP-2" (pad-connector wm pad window)) "not where last summoned")
        (is (equal (list a "DP-1") (keyboard-on wm seat)) "the keyboard moved")
        (is (null (focus-sent wm)) "pad-arrival asked for the keyboard")))))

(test the-first-of-two-claims-takes-the-first-window-and-no-keyboard-from-another-display
  (with-app-pad (spawns :travels nil)
    (multiple-value-bind (wm seat pad) (app-pad-wm)
      (second-summon wm)
      (focus-sent wm)
      (let ((keyboard (keyboard-on wm seat))
            (window (arriving-window wm "app")))
        (adopt-windows wm)
        (is (equal "DP-1" (pad-connector wm pad window)) "not on the display it was started for")
        (is (equal keyboard (keyboard-on wm seat)) "the keyboard was pulled back")
        (is (null (focus-sent wm)) "pad-arrival asked for the keyboard")))))

(test pad-arrival-focuses-the-window-on-the-display-it-lands-on-where-the-summon-left-the-keyboard
  (with-app-pad (spawns :travels nil)
    (multiple-value-bind (wm seat) (app-pad-wm)
      (run-command wm #'show-pad "app")
      (focus-sent wm)
      (let ((window (arriving-window wm "app")))
        (adopt-windows wm)
        (is (equal (list window "DP-1") (keyboard-on wm seat)) "the arrival took no keyboard")
        (is (equal (list (window-proxy window)) (mapcar #'third (focus-sent wm)))
            "not one request")))))

(test pad-arrival-on-an-empty-display-does-not-pull-the-keyboard-from-another-empty-one
  (with-app-pad (spawns :travels nil)
    (multiple-value-bind (wm seat pad a) (app-pad-wm)
      (orrery.wm::cell-remove-floats (cell-of wm pad "DP-1"))
      (edit-tree (cell-of wm (current-context wm) "DP-1") (constantly (tree-of '(share-h ()))))
      (orrery.wm::forget-cell-windows wm (cell-of wm (current-context wm) "DP-1") (list a))
      (run-command wm #'show-pad "app")
      (focus-monitor seat (monitor-on wm "DP-2") wm)
      (is (equal '(nil "DP-2") (keyboard-on wm seat)) "fixture: the keyboard is not on DP-2")
      (focus-sent wm)
      (let ((window (arriving-window wm "app")))
        (adopt-windows wm)
        (is (equal "DP-1" (pad-connector wm pad window)) "fixture: not on DP-1")
        (is (equal '(nil "DP-2") (keyboard-on wm seat)) "the keyboard was pulled back")
        (is (null (focus-sent wm)) "pad-arrival asked for the keyboard")))))

(test showing-the-pad-tier-brings-a-pad-that-travels
  (dolist (command '(show-tier toggle-show-tier))
    (destructuring-bind (p) (adopted-windows :p)
      (with-app-pad (spawns)
        (multiple-value-bind (wm seat pad a) (app-pad-wm :window p)
          (show-on wm pad "DP-1")
          (setf (pad-shown-p wm) nil)
          (orrery.wm::cell-remove-floats (cell-of wm pad "DP-1"))
          (orrery.wm::cell-remove-floats (cell-of wm pad "DP-2"))
          (add-floats (cell-of wm pad "DP-2") (floats-in-box p))
          (focus-sent wm)
          (is-true (run-command wm command :pad) "~A: not shown" command)
          (is (equal "DP-1" (pad-connector wm pad p)) "~A: not brought" command)
          (is (equal '("DP-1") (showing wm pad)) "~A: shown elsewhere" command)
          (is (equal (list a "DP-1") (keyboard-on wm seat)) "~A: keyboard" command)
          (is (= 0 spawns) "~A: launched" command))))))

(test carry-to-pad-keeps-the-run-selected-where-the-pad-then-is
  (destructuring-bind (b p) (adopted-windows :b :p)
    (with-app-pad (spawns)
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
        (tile-last (cell-of wm (current-context wm) "DP-1") b)
        (register-also wm b)
        (show-on wm pad "DP-2")
        (select-tiles wm 2)
        (is-true (seat-selection seat) "fixture: nothing is selected")
        (warnings-from (lambda () (run-command wm #'carry-to-pad "app")))
        (is (equal "DP-1" (pad-connector wm pad b)) "fixture: not carried")
        (is-true (seat-selection seat) "the selection was lost")))))

(test a-refused-pad-command-changes-nothing-on-two-displays
  (destructuring-bind (p) (adopted-windows :p)
    (with-app-pad (spawns)
      (multiple-value-bind (wm seat pad a) (app-pad-wm :window p)
        (declare (ignore seat))
        (name-context wm (current-context wm) "web")
        (show-on wm pad "DP-2")
        (dolist (command (list #'send-to-pad #'carry-to-pad #'show-pad #'toggle-show-pad))
          (is-refused-unchanged wm "not a pad" command "web"))
        (define-pad "app" :app-id "app" :box '(0 0) :spawn (lambda () (incf spawns)))
        (dolist (command (list #'show-pad #'toggle-show-pad))
          (is-refused-unchanged wm "its box is a problem" command "app"))
        (setf (window-closed-p a) t)
        (dolist (command (list #'send-to-pad #'carry-to-pad))
          (is-refused-unchanged wm "cannot be sent now" command "app"))
        (is (= 0 spawns) "a refused command launched")))))

(test a-pad-defined-without-saying-whether-it-travels-does
  (destructuring-bind (p) (adopted-windows :p)
    (let ((*pads* '()))
      (orrery.commands::define-pad* "app" :app-id "app" :spawn (lambda ()))
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
        (declare (ignore seat))
        (run-command wm #'show-pad "app")
        (is (equal "DP-1" (pad-connector wm pad p)) "not brought to the display")))))

(test a-pad-with-no-definition-does-not-travel
  (destructuring-bind (p) (adopted-windows :p)
    (let ((*pads* '()))
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
        (declare (ignore seat))
        (run-command wm #'show-pad "app")
        (is (equal "DP-2" (pad-connector wm pad p)) "brought to the display")))))

(test showing-the-pad-tier-of-a-shown-pad-leaves-its-launch-the-keyboard
  (with-app-pad (spawns)
    (multiple-value-bind (wm seat) (app-pad-wm :outputs (list (first *two-outputs*)))
      (run-command wm #'show-pad "app")
      (run-command wm #'show-tier :pad)
      (let ((window (arriving-window wm "app")))
        (adopt-windows wm)
        (is (equal (list window "DP-1") (keyboard-on wm seat)) "the arrival took no keyboard")))))

(test showing-the-pad-tier-leaves-a-pad-that-does-not-travel-where-it-is
  (destructuring-bind (p) (adopted-windows :p)
    (with-app-pad (spawns :travels nil)
      (multiple-value-bind (wm seat pad) (app-pad-wm)
        (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
        (register-also wm p)
        (show-on wm pad "DP-2")
        (setf (pad-shown-p wm (monitor-on wm "DP-2")) nil)
        (focus-monitor seat (monitor-on wm "DP-2") wm)
        (is-true (run-command wm #'show-tier :pad) "not shown")
        (is (equal "DP-1" (pad-connector wm pad p)) "the window was brought")))))

(test a-pad-that-does-not-travel-launches-on-a-display-whose-own-cell-is-empty
  (destructuring-bind (p) (adopted-windows :p)
    (with-app-pad (spawns :travels nil)
      (multiple-value-bind (wm seat pad) (app-pad-wm)
        (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
        (register-also wm p)
        (focus-monitor seat (monitor-on wm "DP-2") wm)
        (run-command wm #'show-pad "app")
        (is (= 1 spawns) "~D starts" spawns)))))

(test a-jump-to-a-travelling-pad-focuses-its-window-on-the-display-it-comes-to
  (destructuring-bind (p) (adopted-windows :p)
    (with-app-pad (spawns)
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
        (tile-last (cell-of wm (current-context wm) "DP-2") p)
        (run-command wm #'focus-window p pad)
        (is (equal (list p "DP-1") (keyboard-on wm seat))
            "keyboard ~S" (keyboard-on wm seat))))))

(test hiding-another-displays-pad-forgets-that-displays-summoner-only
  (multiple-value-bind (wm seat pad) (app-pad-wm)
    (let ((other (monitor-on wm "DP-2")))
      (summon-pad pad seat wm nil (monitor-on wm "DP-1"))
      (summon-pad pad seat wm nil other)
      (is-true (and (summoner-of wm "DP-1") (summoner-of wm "DP-2"))
               "fixture: a display records no summoner")
      (setf (pad-shown-p wm other) nil)
      (is (null (summoner-of wm "DP-2")) "the hidden display keeps its summoner")
      (is-true (summoner-of wm "DP-1") "the focused display lost its summoner"))))

(test bring-pad-has-every-seat-remember-a-window-where-it-went
  (destructuring-bind (p) (adopted-windows :p)
    (let ((seats (list (make-seat :one) (make-seat :two))))
      (multiple-value-bind (wm seat pad) (app-pad-wm :window p :seats seats)
        (declare (ignore seat))
        (show-on wm pad "DP-2")
        (dolist (seat seats)
          (take-focus seat p wm (monitor-on wm "DP-2")))
        (bring-pad pad (monitor-on wm "DP-1") wm)
        (dolist (seat seats)
          (is (equal (list p) (history-windows (seat-stored-history seat)
                                               (cell-of wm pad "DP-1")))
              "~S does not remember the window there" seat))))))

(test bring-pad-leaves-no-guest-in-any-cell-of-the-pad
  (destructuring-bind (p q) (adopted-windows :p :q)
    (multiple-value-bind (wm seat pad) (app-pad-wm)
      (declare (ignore seat))
      (let* ((here (cell-of wm pad "DP-1"))
             (there (cell-of wm pad "DP-2"))
             (elsewhere (cell-of wm (current-context wm) "DP-2"))
             (away (list (monitor-id (monitor-on wm "DP-2")))))
        (add-floats here (floats-in-box p))
        (add-floats there (floats-in-box q))
        (register-windows wm p q)
        (setf (cell-guests here) (list (guest p away))
              (cell-guests there) (list (guest q away))
              (cell-guests elsewhere) (list (guest p away)))
        (bring-pad pad (monitor-on wm "DP-1") wm)
        (is (null (cell-guests here)) "the cell it is brought to keeps a guest")
        (is (null (cell-guests there)) "a cell it left keeps a guest")
        (is (= 1 (length (cell-guests elsewhere))) "a guest outside the pad went")))))

(test a-move-to-a-pad-that-travels-names-the-cell-where-the-pad-is
  ;; PAD-MONITOR: DP-2, whose cell of the pad alone holds a window
  (loop for (travels connector) in '((t "DP-2") (nil "DP-1"))
        do (dolist (command '(move-to-context move-window))
             (dolist (kind '(:window :container))
               (destructuring-bind (p q r) (adopted-windows :p :q :r)
                 (with-app-pad (spawns :travels travels)
                   (multiple-value-bind (wm seat pad) (app-pad-wm :window p)
                     (let ((item (if (eq kind :window) q (list 'share-h nil q r))))
                       (add-floats (cell-of wm (current-context wm) "DP-1")
                                   (floats-in-box (list item)))
                       (register-also wm q r)
                       (focus-in-order seat (cell-of wm (current-context wm) "DP-1")
                                       (list q) wm)
                       (ecase command
                         (move-to-context
                          (when (eq kind :container)
                            (select-up wm 1))
                          (run-command wm #'move-to-context pad))
                         (move-window
                          (run-command wm #'move-window q pad)))
                       (is (equal (list connector) (holds-on wm pad q))
                           "~A ~A travels ~A" command kind travels)))))))))

(test a-context-of-the-sequence-with-a-travelling-pads-name-is-not-the-pad
  (destructuring-bind (q r) (adopted-windows :q :r)
    (with-app-pad (spawns)
      (let* ((wm (register-windows
                  (two-monitor-wm :contexts '((:name "app")) :floating (floats-in-box q))
                  q r))
             (named (find-context wm "app")))
        (add-floats (cell-of wm named "DP-2") (floats-in-box r))
        (focus-in-order (wm-seat wm) (cell-of wm (current-context wm) "DP-1") (list q) wm)
        (run-command wm #'move-to-context "app")
        (is (equal '("DP-1") (holds-on wm named q)))))))
