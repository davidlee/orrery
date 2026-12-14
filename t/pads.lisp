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
         (cell (context-cell pad)))
    (is (equal '(:floating) (context-layers pad)) "a pad draws more than its floats")
    (is (equal '(:floating) (cell-layers wm cell)) "a pad's cell draws more than its floats")
    (is-true (overlay-cell-p wm cell) "a pad's cell is not an overlay cell")
    (is (not (sequence-context-p wm pad)) "the pad is in the WM's sequence")))

(test an-empty-pad-survives-tidy-contexts
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (pad (ensure-pad "notes" wm)))
    (is (null (cell-windows (context-cell pad))) "fixture: the pad holds a window")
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
           (web (context-cell (find-context wm "web"))))
      (is (not (eq web (presented-cell wm))) "fixture: the web cell is presented")
      (is (member b (owned-windows wm web))
          "fixture: the background cell does not own its own window")
      (summon-pad pad (first (wm-seats wm)) wm)
      (is (member b (owned-windows wm (context-cell pad)))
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
      (is (member a (owned-windows wm (context-cell pad)))
          "a hidden pad does not own the window it holds")
      (is (member a (owned-windows wm (pinned-cell wm)))
          "the pin does not own the window a hidden pad also holds")
      (is (not (member a (owned-windows wm (presented-cell wm))))
          "the presented cell owns a window the pin covers"))))

;;; The shown pad (design § The shown pad)

(test summon-pad-makes-the-pad-current-and-shown-and-answers-it
  (let* ((wm (make-pad-wm))
         (pad (find-context wm "pad"))
         (seat (first (wm-seats wm))))
    (is (null (wm-current-pad wm)) "fixture: a fresh WM has a current pad")
    (is-false (pad-shown-p wm) "a pad is shown before any summon")
    (is (eq pad (summon-pad pad seat wm)) "summon-pad did not answer the pad")
    (is (eq pad (wm-current-pad wm)) "the summoned pad is not the current pad")
    (is-true (wm-pad-shown-p wm) "the summoned pad is not marked shown")
    (is-true (pad-shown-p wm) "the summoned pad does not answer pad-shown-p")
    (is (eq pad (shown-pad wm)) "shown-pad is not the pad summoned")))

(test setting-pad-shown-p-hides-the-current-pad-and-shows-it-again
  (let* ((wm (make-pad-wm))
         (pad (find-context wm "pad"))
         (seat (first (wm-seats wm))))
    (summon-pad pad seat wm)
    (setf (pad-shown-p wm) nil)
    (is-false (pad-shown-p wm) "a hidden pad is still shown")
    (is (null (shown-pad wm)) "a hidden pad is the shown pad")
    (is (eq pad (wm-current-pad wm)) "hiding lost the current pad")
    (is-true (setf (pad-shown-p wm) t) "showing the current pad answered false")
    (is-true (pad-shown-p wm) "the pad is not shown after being shown again")
    (is (eq pad (shown-pad wm)) "shown-pad is not the pad shown again")))

(test setting-pad-shown-p-with-no-current-pad-is-refused-and-changes-nothing
  (let ((wm (make-pad-wm :pads '())))
    (multiple-value-bind (warnings result)
        (warnings-from (lambda () (setf (pad-shown-p wm) t)))
      (is (= 1 (length warnings)) "showing with no current pad was not refused")
      (is (null result) "showing with no current pad answered true"))
    (is (null (wm-current-pad wm)) "a refused show made a pad current")
    (is-false (wm-pad-shown-p wm) "a refused show marked a pad shown")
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

(test moving-a-window-into-a-pad-changes-neither-pad-field
  ;; DEC-282: sending a window to a pad, shown or not, changes neither which pad
  ;; is current nor whether it is shown.
  (destructuring-bind (f g) (adopted-windows :f :g)
    (let* ((wm (make-pad-wm :pads '() :floating (floats-in-box f g)))
           (pad (find-context wm "pad"))
           (seat (first (wm-seats wm)))
           (base (current-context wm)))
      (is (eq :moved (move-to-context wm seat f pad base))
          "fixture: the float did not move into the hidden pad")
      (is (null (wm-current-pad wm)) "a move into a hidden pad made it current")
      (is-false (wm-pad-shown-p wm) "a move into a hidden pad showed it")
      (summon-pad pad seat wm)
      (is (eq :moved (move-to-context wm seat g pad base))
          "fixture: the float did not move into the shown pad")
      (is (eq pad (wm-current-pad wm))
          "a move into the shown pad changed the current pad")
      (is-true (wm-pad-shown-p wm) "a move into the shown pad hid it"))))
