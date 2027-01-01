;;;; The commands that name a display (SL-058): which monitor a designator is,
;;;; focusing it, and sending the selection to it. Tests supply the displays.

(in-package #:orrery/tests)

(def-suite* outputs :in :unit)

(defparameter *staggered-outputs*
  '(("A" (0 0 100 100)) ("B" (100 20 200 100)) ("C" (0 100 90 100)))
  "Three displays of unequal size, not aligned: B to the right of A, C below it.")

(defun keyboard-connector (wm)
  "The connector of the display WM's seat has its keyboard on."
  (second (keyboard-on wm (wm-seat wm))))

(defun staggered-wm (&optional (from "A"))
  "A WM on *STAGGERED-OUTPUTS* whose keyboard is on FROM."
  (let ((wm (make-test-wm :outputs *staggered-outputs*)))
    (focus-output-from wm from)
    wm))

(defun focus-output-from (wm connector)
  "Put the keyboard of WM's seat on the display on CONNECTOR."
  (focus-monitor (wm-seat wm) (monitor-on wm connector) wm))

(defun focused-window-wm (&rest arguments)
  "A TWO-DISPLAY-WM built from ARGUMENTS with the keyboard on :A, on DP-1: (values WM SEAT
NEAR FAR A B)."
  (multiple-value-bind (wm seat near far a b) (apply #'two-display-wm arguments)
    (focus-in-order seat near (list a) wm)
    (values wm seat near far a b)))

;;; The designator

(test focus-output-reaches-the-monitor-each-designator-names
  (loop for (from designator to)
          in '(("A" :next "C") ("C" :next "B") ("B" :next "A")
               ("A" :previous "B") ("B" :previous "C") ("C" :previous "A")
               ("A" :right "B") ("A" :down "C") ("C" :up "A") ("B" :left "A")
               ("A" "B" "B") ("C" "A" "A"))
        do (let ((wm (staggered-wm from)))
             (is (null (command-warnings wm #'focus-output designator)))
             (is (equal to (keyboard-connector wm)) "~S from ~A" designator from))))

(test next-and-previous-go-round-two-monitors
  (dolist (designator '(:next :previous))
    (let ((wm (two-monitor-wm)))
      (run-command wm #'focus-output designator)
      (is (equal "DP-2" (keyboard-connector wm)))
      (run-command wm #'focus-output designator)
      (is (equal "DP-1" (keyboard-connector wm))))))

(test a-designator-that-names-no-connected-monitor-is-refused
  (loop for (designator fragment) in '((:left "left") (:up "up") ("HDMI-9" "HDMI-9"))
        do (dolist (command (list #'focus-output #'move-to-output #'carry-to-output))
             (let ((wm (focused-window-wm)))
               (is-refused-unchanged wm fragment command designator)))))

(test a-monitor-that-is-known-but-not-connected-is-refused
  (let ((wm (focused-window-wm)))
    (unplug wm "DP-2")
    (is-refused-unchanged wm "DP-2" #'focus-output "DP-2")
    (is-refused-unchanged wm "right" #'move-to-output :right)))

(test with-nothing-connected-every-designator-is-refused
  (let ((wm (focused-window-wm)))
    (unplug wm "DP-1" "DP-2")
    (dolist (designator '(:next :previous :left :right :up :down "DP-1"))
      (dolist (command (list #'focus-output #'move-to-output #'carry-to-output))
        (is-refused-unchanged wm "output" command designator)))))

(test the-monitor-the-keyboard-is-on-changes-nothing-and-says-nothing
  (loop for (outputs designators)
          in '(((("DP-1" (0 0 100 100))) (:next :previous "DP-1"))
               ((("DP-1" (0 0 100 100)) ("DP-2" (100 0 100 100))) ("DP-1")))
        do (dolist (designator designators)
             (dolist (command (list #'focus-output #'move-to-output #'carry-to-output))
               (destructuring-bind (a) (adopted-windows :a)
                 (let* ((wm (register-windows
                             (make-test-wm :outputs outputs :tree (list 'share-h nil a)
                                           :focus (list a))
                             a))
                        (before (context-state wm))
                        (owned (owned-state wm)))
                   (is (null (command-warnings wm command designator)))
                   (is (equal before (context-state wm)))
                   (is (equal owned (owned-state wm)) "~S ~S" command designator)))))))

(test the-control-socket-takes-an-output-designator
  (let* ((table (reduce #'table-add-type (list (shipped-type "output"))
                        :initial-value (table-add-entry (make-table)
                                                        (shipped-entry "focus-output"))))
         (wm (two-monitor-wm)))
    (flet ((ask (argument)
             (let ((*wm* wm))
               (perform-call (validate-request (make-request :command "focus-output"
                                                             :arguments (list argument))
                                               table)
                             table))))
      (is (eq :done (first (ask "next"))))
      (is (equal "DP-2" (keyboard-connector wm)))
      (is (eq :done (first (ask "left"))))
      (is (equal "DP-1" (keyboard-connector wm)))
      (is (eq :done (first (ask "DP-2"))))
      (is (equal "DP-2" (keyboard-connector wm)))
      (is (eq :refused (first (ask "HDMI-9"))))
      (is (null (orrery.model:parse-output-designator "")) "no connector has no name")
      (is (request-error-named-p
           :bad-arguments
           (validate-request (make-request :command "focus-output" :arguments '(""))
                             table))))))

;;; focus-output

(test each-display-keeps-its-own-layout-and-has-it-again-with-its-context
  "REQ-008: a change of layout on one display leaves the other's, and a context that is
left and returned to has each display's again."
  (with-manage-config
    (multiple-value-bind (wm) (focused-window-wm :contexts '((:name "web")))
      (flet ((is-tiled (near far label)
               (is (equal near (tiles-on wm "DP-1")) "DP-1 ~A" label)
               (is (equal far (tiles-on wm "DP-2")) "DP-2 ~A" label)))
        (run-command wm #'set-rule 'tabbed)
        (is-tiled '(tabbed () :a) '(share-h () :b) "after a change on DP-1")
        (run-command wm #'focus-output "DP-2")
        (run-command wm #'set-rule 'share-v)
        (is-tiled '(tabbed () :a) '(share-v () :b) "after a change on DP-2")
        (run-command wm #'switch-context "web")
        (dolist (connector '("DP-1" "DP-2"))
          (is (null (cell-windows (cell-of wm (current-context wm) connector)))
              "fixture: ~A is not blank" connector))
        (run-command wm #'last-context)
        (is-tiled '(tabbed () :a) '(share-v () :b) "on the return")))))

(test another-seats-output-commands-reckon-from-the-display-its-keyboard-is-on
  (multiple-value-bind (wm seat near far a b)
      (focused-window-wm :seats (list (make-seat :one) (make-seat :two)))
    (declare (ignore near))
    (let ((other (second (wm-seats wm))))
      (take-focus other b wm (monitor-on wm "DP-2"))
      (focus-in-order seat (cell-of wm (current-context wm) "DP-1") (list a) wm)
      (is (equal (list b "DP-2") (keyboard-on wm other)) "fixture")
      (run-command-as wm other #'focus-output :next)
      (is (eq (cell-of wm (current-context wm) "DP-1")
              (nth-value 1 (keyboard-focus other wm))))
      (is (equal (list b) (cell-windows far))))))

(test focus-output-of-an-empty-display-takes-the-keyboard-and-new-windows-there
  (with-manage-config
    (let ((wm (two-monitor-wm)))
      (run-command wm #'focus-output "DP-2")
      (is (eq (cell-of wm (current-context wm) "DP-2")
              (nth-value 1 (keyboard-focus (wm-seat wm) wm))))
      (let ((window (arriving-window wm "new")))
        (manage-sent wm)
        (is (equal (list window) (cell-windows (cell-of wm (current-context wm) "DP-2"))))))))

(test focus-output-drops-a-pending-step
  (with-zero-style
    (multiple-value-bind (wm seat near far a) (focused-window-wm)
      (declare (ignore far a))
      (destructuring-bind (c) (adopted-windows :c)
        (register-also wm c)
        (tile-last near c)
        (start-previewing wm seat :step :c)
        (run-command wm #'focus-output :next)
        (is (null (seat-pending seat)))
        (is (equal "DP-2" (keyboard-connector wm)))))))

;;; move-to-output and carry-to-output

(test move-to-output-sends-the-window-and-leaves-the-keyboard
  (multiple-value-bind (wm seat near far a b) (focused-window-wm)
    (destructuring-bind (c) (adopted-windows :c)
      (register-also wm c)
      (tile-last near c)
      (focus-in-order seat near (list c a) wm)
      (run-command wm #'move-to-output :next)
      (is (equal (list c) (cell-windows near)))
      (is (equal (list b a) (cell-windows far)))
      (is (equal (list c "DP-1") (keyboard-on wm seat))))))

(test carry-to-output-takes-the-keyboard-with-the-window
  (multiple-value-bind (wm seat near far a b) (focused-window-wm)
    (run-command wm #'carry-to-output "DP-2")
    (is (null (cell-windows near)))
    (is (equal (list b a) (cell-windows far)))
    (is (equal (list a "DP-2") (keyboard-on wm seat)))))

(test a-run-goes-whole-to-the-other-display
  (dolist (command (list #'move-to-output #'carry-to-output))
    (multiple-value-bind (wm seat near far a b) (focused-window-wm)
      (destructuring-bind (c) (adopted-windows :c)
        (register-also wm c)
        (tile-last near c)
        (focus-in-order seat near (list a) wm)
        (run-command wm #'start-span)
        (run-command wm #'span-forward)
        (run-command wm command :next)
        (is (null (cell-windows near)))
        (is (equal (list b a c) (cell-windows far)))))))

(test a-container-arrives-as-a-container-and-stays-selected-when-carried
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (let* ((wm (register-windows
                (two-monitor-wm :tree (list 'share-h nil (list 'share-v nil a b) c))
                a b c))
           (near (cell-of wm (current-context wm) "DP-1"))
           (far (cell-of wm (current-context wm) "DP-2")))
      (focus-in-order (wm-seat wm) near (list a) wm)
      (select-up wm 1)
      (run-command wm #'carry-to-output :next)
      (is (equal (list c) (cell-windows near)))
      (is (equal (list a b) (cell-windows far)))
      (is (container-p (selected-container wm))))))

(test a-floating-window-and-a-floating-container-arrive-floating
  (loop for (kind command) in '((:window move-to-output) (:window carry-to-output)
                                (:container move-to-output) (:container carry-to-output))
        do (destructuring-bind (p q) (adopted-windows :p :q)
             (let* ((item (if (eq kind :window) p (list 'share-h nil p q)))
                    (wm (register-windows
                         (two-monitor-wm :floating (floats-in-box (list item))) p q))
                    (near (cell-of wm (current-context wm) "DP-1"))
                    (far (cell-of wm (current-context wm) "DP-2")))
               (focus-in-order (wm-seat wm) near (list p) wm)
               (when (eq kind :container)
                 (select-up wm 1))
               (run-command wm command :next)
               (is (null (cell-floating near)) "~A ~A" kind command)
               (is (holding-entry (cell-floating far) p) "~A ~A" kind command)))))

(test a-window-that-both-displays-hold-leaves-only-the-one-it-was-sent-from
  (loop for (command keyboard) in '((move-to-output (nil "DP-1")) (carry-to-output (:a "DP-2")))
        do (multiple-value-bind (wm seat near far a b) (focused-window-wm)
             (tile-last far a)
             (run-command wm command :next)
             (is (null (cell-windows near)))
             (is (equal (list b a) (cell-windows far)))
             (is (equal (list (and (first keyboard) a) (second keyboard))
                        (keyboard-on wm seat))
                 "~A" command))))

(test a-held-display-takes-the-window-into-the-context-it-holds
  (dolist (command '(move-to-output carry-to-output))
    (multiple-value-bind (wm seat near far a b)
        (focused-window-wm :contexts '((:name "web")))
      (declare (ignore seat far b))
      (hold wm "web" "DP-2")
      (run-command wm command :next)
      (is (null (cell-windows near)) "~A" command)
      (is (equal (list a) (cell-windows (cell-of wm "web" "DP-2"))) "~A" command))))

(test a-pin-sent-to-a-display-is-a-pin-there-and-in-no-other-cell
  (loop for (command keyboard) in '((move-to-output (nil "DP-1")) (carry-to-output (:p "DP-2")))
        do (destructuring-bind (p) (windows-named '(:p) (windows-by-name :p))
             (let* ((wm (make-pinned-wm :outputs *two-outputs*
                                        :pinned (floats-in-box p) :pinned-focus (list p)))
                    (seat (wm-seat wm)))
               (run-command wm command :next)
               (is (equal '("DP-2") (holds-on wm (pinned-context wm) p)))
               (is (null (holds-on wm (current-context wm) p)))
               (is (equal (list (and (first keyboard) p) (second keyboard))
                          (keyboard-on wm seat))
                   "~A" command)))))

(test a-window-of-a-pad-goes-to-the-presented-cell-floating
  (loop for (command keyboard) in '((move-to-output "DP-1") (carry-to-output "DP-2"))
        do (destructuring-bind (p) (adopted-windows :p)
             (multiple-value-bind (wm seat pad a) (app-pad-wm)
               (declare (ignore a))
               (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
               (register-also wm p)
               (summon-pad pad seat wm p)
               (run-command wm command :next)
               (is (null (holds-on wm pad p)))
               (is (equal '("DP-2") (holds-on wm (current-context wm) p)))
               (is (holding-entry (cell-floating (cell-of wm (current-context wm) "DP-2")) p))
               (is (equal keyboard (keyboard-connector wm)) "~A" command)))))

(test a-window-in-an-embed-leaves-the-embeds-home
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w2))
    (tile-last host (embed-of wm web "DP-1"))
    (focus-in-order (wm-seat wm) host (list w1) wm)
    (run-command wm #'carry-to-output :next)
    (is (null (holds-on wm web w1)))
    (is (equal '("DP-2") (holds-on wm (current-context wm) w1)))
    (is (equal (list w1 "DP-2") (keyboard-on wm (wm-seat wm))))))

(test a-floating-container-sent-to-a-display-reveals-the-floats-as-a-window-does
  (dolist (kind '(:window :container))
    (destructuring-bind (p q) (adopted-windows :p :q)
      (multiple-value-bind (wm seat pad a) (app-pad-wm)
        (declare (ignore a))
        (add-floats (cell-of wm pad "DP-1")
                    (floats-in-box (list (if (eq kind :window) p (list 'share-h nil p q)))))
        (register-windows wm p q)
        (setf (context-floats-shown-p (current-context wm)) nil)
        (summon-pad pad seat wm p)
        (when (eq kind :container)
          (select-up wm 1))
        (run-command wm #'move-to-output :next)
        (is (equal '("DP-2") (holds-on wm (current-context wm) p)))
        (is-true (context-floats-shown-p (current-context wm)) "reveal: ~A" kind)))))

(test a-float-moved-to-a-context-that-is-not-current-reveals-nothing
  (destructuring-bind (p) (adopted-windows :p)
    (let* ((wm (register-windows
                (make-test-wm :contexts '((:name "web")) :floating (floats-in-box p))
                p))
           (web (find-context wm "web")))
      (focus-in-order (wm-seat wm) (presented-cell wm) (list p) wm)
      (setf (context-floats-shown-p web) nil)
      (run-command wm #'move-to-context web)
      (is (equal '(nil) (holds-on wm web p)) "fixture: it did not move")
      (is (not (context-floats-shown-p web)) "reveal"))))

(test carry-to-output-of-what-an-embed-shows-from-there-takes-the-keyboard-to-it
  ;; A embeds web's cell of B, which B shows: what is sent is there already
  (dolist (command (list #'carry-to-output #'move-to-output))
    (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
      (declare (ignore w1))
      (tile-last host (embed-of wm web "DP-2"))
      (hold wm web "DP-2")
      (focus-in-order (wm-seat wm) host (list w2) wm)
      (flet ((trees ()
               (mapcar #'cell-proxy-form (list host (cell-of wm web "DP-2")))))
        (let ((before (trees)))
          (is (null (command-warnings wm command :next)))
          (is (equal before (trees)) "~A" command))
        (is (equal (list w2 (if (eq command #'carry-to-output) "DP-2" "DP-1"))
                   (keyboard-on wm (wm-seat wm)))
            "~A" command)))))

(test a-run-an-embed-shows-stays-selected-when-carried-to-its-home
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w1))
    (destructuring-bind (c) (adopted-windows :c)
      (register-also wm c)
      (tile-last (cell-of wm web "DP-2") c)
      (tile-last host (embed-of wm web "DP-2"))
      (hold wm web "DP-2")
      (focus-in-order (wm-seat wm) host (list w2) wm)
      (run-command wm #'start-span)
      (run-command wm #'span-forward)
      (is (= 2 (length (run-command wm #'orrery.commands::selected-run))) "fixture")
      (run-command wm #'carry-to-output :next)
      (is (equal "DP-2" (keyboard-connector wm)))
      (is (= 2 (length (run-command wm #'orrery.commands::selected-run)))))))

;;; While a switch previews a window on another display

(defun previewing-other-display-wm ()
  "A SIDE-BY-SIDE with the keyboard on :A, on A, and a switch previewing :X, on B."
  (let ((wm (side-by-side 'a '(share-h () b a) '(share-h () x y))))
    (focus-names wm "B" '(x))
    (focus-names wm "A" '(b a))
    (start-previewing wm (wm-seat wm) :switch :x)
    wm))

(test the-selection-is-sent-from-the-display-of-the-previewed-window
  (dolist (command (list #'move-to-output #'carry-to-output))
    (with-manage-config
      (let ((wm (previewing-other-display-wm)))
        (run-command wm command :next)
        (is (equal '(share-h () :b :a :x) (tiles-on wm "A")) "~A" command)
        (is (equal '(share-h () :y) (tiles-on wm "B")) "~A" command)
        (is (equal '(:x "A") (keyboard-place-on wm)) "~A" command)))))

(test focus-output-during-a-preview-drops-it-and-measures-from-the-committed-focus
  (loop for (output expected) in '((:next (:x "B"))
                                   ;; nowhere to go
                                   ("A" (:a "A")))
        do (with-manage-config
             (let ((wm (previewing-other-display-wm)))
               (run-command wm #'focus-output output)
               (is (null (seat-pending (wm-seat wm))) "~S" output)
               (is (equal expected (keyboard-place-on wm)) "~S" output)))))

(test focus-output-refused-during-a-preview-leaves-it
  ;; :left is refused when reckoned from the committed focus alone
  (with-manage-config
    (dolist (output '(:left "HDMI-9"))
      (let* ((wm (previewing-other-display-wm))
             (place (keyboard-place-on wm)))
        (is-refused-unchanged wm "no output" #'focus-output output)
        (is-true (seat-pending (wm-seat wm)))
        (is (equal place (keyboard-place-on wm)))))))

(test a-carry-with-every-display-held-is-refused
  (multiple-value-bind (wm) (focused-window-wm :contexts '((:name "web")))
    (hold wm (current-context wm) "DP-1" "DP-2")
    (is-refused-unchanged wm "held" #'carry-to-next-context)))

;;; A display that keeps its context

(defun context-names-on (wm)
  "The name of the context each display of WM shows, by connector: (SHOWN HELD), HELD the
name of the one it holds, or NIL."
  (loop for monitor in (sort (copy-list (wm-monitors wm)) #'string< :key #'monitor-connector)
        for held = (monitor-held-context monitor)
        collect (list (orrery.wm::context-name (orrery.wm::monitor-context monitor wm))
                      (and held (orrery.wm::context-name held)))))

(defun holding-wm (count &rest held)
  "A DISPLAYS-WM of COUNT displays whose context \"here\" tiles :A, focused, on DP-1, with
HELD, (CONNECTOR CONTEXT), holding: (values WM SEAT A)."
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (register-windows (displays-wm count) a))
           (seat (wm-seat wm)))
      (tile-last (cell-of wm "here" "DP-1") a)
      (focus-in-order seat (cell-of wm "here" "DP-1") (list a) wm)
      (loop for (connector context) in held
            do (hold wm context connector))
      (values wm seat a))))

(test toggle-hold-keeps-the-context-of-the-focused-display-while-the-others-switch
  (with-manage-config
    (multiple-value-bind (wm seat a) (holding-wm 3)
      (let ((w (first (adopted-windows :w))))
        (register-also wm w)
        (dolist (connector '("DP-1" "DP-2"))
          (tile-last (cell-of wm "web" connector) w)
          (focus-in-order seat (cell-of wm "web" connector) (list w)))
        (focus-in-order seat (cell-of wm "here" "DP-1") (list a) wm)
        (run-command wm #'toggle-hold)
        (is (equal '(("here" "here") ("here" nil) ("here" nil)) (context-names-on wm)))
        (is (equal (list a "DP-1") (keyboard-on wm seat)))
        (run-command wm #'switch-context "web")
        (is (equal '(("here" "here") ("web" nil) ("web" nil)) (context-names-on wm)))
        (is (equal (list w "DP-2") (keyboard-on wm seat)))
        (run-command wm #'focus-output "DP-1")
        (is (equal (list a "DP-1") (keyboard-on wm seat)))
        (run-command wm #'toggle-hold)
        (is (equal '(("web" nil) ("web" nil) ("web" nil)) (context-names-on wm)))
        (is (equal (list w "DP-1") (keyboard-on wm seat)))))))

(test toggle-hold-sets-a-hold-and-changes-nothing-else
  (with-manage-config
    (multiple-value-bind (wm) (holding-wm 2)
      (let ((before (context-state wm))
            (order (copy-list (wm-monitors wm))))
        (is (null (command-warnings wm #'toggle-hold)))
        (is (equal before (context-state wm)))
        (is (equal order (wm-monitors wm)))
        (is (equal '(("here" "here") ("here" nil)) (context-names-on wm)))))))

(test toggle-hold-holds-the-context-the-focused-display-shows-held-or-shared
  ;; a second hold, of the context a switch went to
  (with-manage-config
    (multiple-value-bind (wm) (holding-wm 2)
      (run-command wm #'toggle-hold)
      (run-command wm #'switch-context "web")
      (run-command wm #'toggle-hold)
      (is (equal '(("here" "here") ("web" "web")) (context-names-on wm))))))

(test with-every-display-held-a-switch-is-refused-until-toggle-hold-releases-one
  (with-manage-config
    (dolist (count '(1 2 3))
      (multiple-value-bind (wm) (holding-wm count)
        (loop repeat count
              do (run-command wm #'toggle-hold)
                 (run-command wm #'focus-output :next))
        (is-refused-unchanged wm "All outputs held" #'switch-context "web")
        (run-command wm #'toggle-hold)
        (is (null (command-warnings wm #'switch-context "web")))
        (is (equal (cons '("web" nil)
                         (loop repeat (1- count) collect '("here" "here")))
                   (context-names-on wm))
            "~D displays" count)))))

(test a-context-was-last-used-on-the-display-toggle-hold-released
  (with-manage-config
    (multiple-value-bind (wm) (holding-wm 3 '("DP-1" "here"))
      (run-command wm #'switch-context "web")
      (run-command wm #'focus-output "DP-1")
      (run-command wm #'toggle-hold)
      (run-command wm #'switch-context "other")
      (run-command wm #'focus-output "DP-3")
      (run-command wm #'switch-context "web")
      (is (equal "DP-1" (keyboard-connector wm))))))

(test toggle-hold-leaves-the-keyboard-in-a-pin-or-a-shown-pad
  (dolist (kind '(:pin :pad))
    (with-manage-config
      (multiple-value-bind (wm seat) (holding-wm 2 '("DP-1" "here"))
        (let ((p (first (adopted-windows :p)))
              (overlay (if (eq kind :pin) (pinned-context wm) (ensure-pad "pad" wm))))
          (register-also wm p)
          (run-command wm #'switch-context "web")
          (add-floats (cell-of wm overlay "DP-1") (floats-in-box p))
          (run-command wm #'focus-output "DP-1")
          (when (eq kind :pad)
            (show-on wm overlay "DP-1"))
          (focus-in-order seat (cell-of wm overlay "DP-1") (list p) wm)
          (run-command wm #'toggle-hold)
          (is (equal '(("web" nil) ("web" nil)) (context-names-on wm)) "~A" kind)
          (is (equal (list p "DP-1") (keyboard-on wm seat)) "~A" kind))))))

(test toggle-hold-during-a-preview-acts-on-the-focused-display
  (with-manage-config
    (let* ((wm (previewing-other-display-wm))
           (held (lambda () (mapcar (lambda (connector)
                                      (and (monitor-held-context (monitor-on wm connector)) t))
                                    '("A" "B")))))
      (run-command wm #'toggle-hold)
      (is (equal '(t nil) (funcall held)))
      (is-true (seat-pending (wm-seat wm)) "setting a hold ended the preview")
      (run-command wm #'toggle-hold)
      (is (equal '(nil nil) (funcall held)))
      (is (equal '(:a "A") (keyboard-place-on wm))))))

(test a-blank-context-only-a-hold-kept-goes-with-it
  ;; released by the command, and by a jump to :X, in "web" there
  (dolist (release (list #'toggle-hold
                         (lambda ()
                           (let ((*jump-behind-hold* :release))
                             (focus-window (called *wm* :x) "web")))))
    (with-manage-config
      (multiple-value-bind (wm) (holding-wm 2)
        (let ((blank (trailing-context wm))
              (x (first (adopted-windows :x))))
          (register-also wm x)
          (tile-last (cell-of wm "web" "DP-1") x)
          (run-command wm #'switch-context blank)
          (run-command wm #'focus-output "DP-1")
          (run-command wm #'toggle-hold)
          (run-command wm #'switch-context "other")
          (run-command wm #'focus-output "DP-1")
          (swap-contexts wm blank (find-context wm "other"))
          (is (eq blank (find-context wm blank)) "fixture: the hold does not keep it")
          (run-command wm release)
          (is (null (find-context wm blank)))
          (is (null (monitor-held-context (monitor-on wm "DP-1")))))))))

;;; A jump to a window behind a hold: what *JUMP-BEHIND-HOLD* says

(defun behind-hold-wm (count held &rest places)
  "A HOLDING-WM of COUNT displays and HELD, with a window :X of the app \"app\" tiled in the
cells PLACES, (CONTEXT CONNECTOR), name: (values WM SEAT A X)."
  (multiple-value-bind (wm seat a) (apply #'holding-wm count held)
    (let ((x (first (windows-of-app "app" :x))))
      (register-also wm x)
      (loop for (context connector) in places
            do (tile-last (cell-of wm context connector) x))
      (values wm seat a x))))

(defparameter *jumps*
  (list (list :focus-window (lambda () (focus-window (called *wm* :x))))
        (list :named (lambda () (focus-window (called *wm* :x) "web")))
        (list :raise-or-run (lambda () (raise-or-run "app" "false")))
        (list :raise-or-run-show (lambda () (raise-or-run "app" "false" :show))))
  "(LABEL FUNCTION) of each command that jumps to :X of a BEHIND-HOLD-WM.")

(test a-jump-behind-a-hold-does-what-the-option-says
  ;; (LABEL COUNT HELD PLACES &key RELEASE BRING REFUSE LAST), :X being in PLACES. Each of the
  ;; three is a part of the text of the refusal, or where :X then has the keyboard and what
  ;; the displays show (CONTEXT-NAMES-ON); :X is then there and, of "web", nowhere else.
  (with-manage-config
    (loop
      for (label count held places . outcomes)
        in '((:focused-display 2 (("DP-1" "here")) (("web" "DP-1"))
              :release ("DP-1" ("web" nil) ("web" nil))
              :bring ("DP-2" ("here" "here") ("web" nil))
              :refuse "DP-1 is held on context here")
             (:other-display 2 (("DP-2" "other")) (("web" "DP-2"))
              :release ("DP-2" ("web" nil) ("web" nil))
              :bring ("DP-1" ("web" nil) ("other" "other"))
              :refuse "DP-2 is held on context other")
             (:every-display-on-others 2 (("DP-1" "here") ("DP-2" "other")) (("web" "DP-1"))
              :release ("DP-1" ("web" nil) ("other" "other"))
              :bring "All outputs held"
              :refuse "DP-1 is held on context here")
             (:every-display-the-unfocused-one 2 (("DP-1" "here") ("DP-2" "other"))
              (("web" "DP-2"))
              :release ("DP-2" ("here" "here") ("web" nil))
              :bring "All outputs held"
              :refuse "DP-2 is held on context other")
             ;; nothing switches when it is brought: a third display would show it
             (:every-display-one-on-its-context 3
              (("DP-1" "here") ("DP-2" "web") ("DP-3" "other")) (("web" "DP-1"))
              :release ("DP-1" ("web" nil) ("web" "web") ("other" "other"))
              :bring ("DP-2" ("here" "here") ("web" "web") ("other" "other"))
              :refuse "DP-1 is held on context here")
             (:third-follows 3 (("DP-1" "here") ("DP-2" "other")) (("web" "DP-2"))
              :release ("DP-2" ("here" "here") ("web" nil) ("web" nil))
              :bring ("DP-3" ("here" "here") ("other" "other") ("web" nil))
              :refuse "DP-2 is held on context other")
             (:last-used-on-the-third 3 (("DP-2" "other")) (("web" "DP-2")) :last "DP-3"
              :release ("DP-2" ("web" nil) ("web" nil) ("web" nil))
              :bring ("DP-3" ("web" nil) ("other" "other") ("web" nil))
              :refuse "DP-2 is held on context other")
             (:one-display 1 (("DP-1" "here")) (("web" "DP-1"))
              :release ("DP-1" ("web" nil))
              :bring "All outputs held"
              :refuse "DP-1 is held on context here"))
      do (loop
           for option in '(:release :bring :refuse)
           for outcome = (getf outcomes option)
           do (loop
                for (jump function) in *jumps*
                do (multiple-value-bind (wm seat a x)
                       (apply #'behind-hold-wm count held places)
                     (declare (ignore a))
                     (when (getf outcomes :last)
                       (last-used-on wm "web" (getf outcomes :last)))
                     (let ((*jump-behind-hold* option))
                       (if (stringp outcome)
                           (is-refused-unchanged wm outcome function)
                           (let ((case (list label option jump)))
                             (is (null (command-warnings wm function)) "~A" case)
                             (is (equal (list x (first outcome)) (keyboard-on wm seat))
                                 "~A: the keyboard" case)
                             (is (equal (rest outcome) (context-names-on wm))
                                 "~A: the displays" case)
                             (is (equal (list (first outcome)) (holds-on wm "web" x))
                                 "~A: its cells" case))))))))))

(test a-bring-to-a-display-held-on-the-context-switches-nothing
  ;; not even DP-3, which would follow
  (with-manage-config
    (multiple-value-bind (wm seat a x) (behind-hold-wm 3 '(("DP-1" "here") ("DP-2" "web"))
                                                       '("web" "DP-1"))
      (declare (ignore a))
      (last-used-on wm "web" "DP-2")
      (let ((*jump-behind-hold* :bring))
        (run-command wm #'focus-window x))
      (is (equal (list x "DP-2") (keyboard-on wm seat)))
      (is (equal '(("here" "here") ("web" "web") ("here" nil)) (context-names-on wm))))))

(test a-jump-to-a-window-that-needs-no-release-asks-no-option
  ;; (LABEL HELD PLACES JUMPS EXPECTED): :X is behind DP-1's hold, and in a cell on display or
  ;; one a switch shows. EXPECTED is its display and what the two show.
  (with-manage-config
    (loop for (label held places jumps expected)
            in '((:shown-in-the-shared-context (("DP-1" "here")) (("web" "DP-1") ("here" "DP-2"))
                  (:focus-window :raise-or-run :raise-or-run-show)
                  ("DP-2" ("here" "here") ("here" nil)))
                 (:shown-in-a-held-context (("DP-1" "here") ("DP-2" "other"))
                  (("web" "DP-1") ("other" "DP-2"))
                  (:focus-window :raise-or-run :raise-or-run-show)
                  ("DP-2" ("here" "here") ("other" "other")))
                 (:in-a-cell-not-behind-it (("DP-1" "here")) (("web" "DP-1") ("web" "DP-2"))
                  (:focus-window :named :raise-or-run :raise-or-run-show)
                  ("DP-2" ("here" "here") ("web" nil))))
          do (dolist (option '(:release :bring :refuse))
               (dolist (jump jumps)
                 (multiple-value-bind (wm seat a x) (apply #'behind-hold-wm 2 held places)
                   (declare (ignore a))
                   (let ((*jump-behind-hold* option))
                     (is (null (command-warnings wm (second (assoc jump *jumps*))))
                         "~A ~A ~A" label option jump))
                   (is (equal (list x (first expected)) (keyboard-on wm seat))
                       "~A ~A ~A" label option jump)
                   (is (equal (rest expected) (context-names-on wm))
                       "~A ~A ~A" label option jump)
                   (is-true (cell-holds-window-p (cell-of wm "web" "DP-1") x)
                            "~A ~A ~A: it was moved" label option jump)))))))

(test a-jump-behind-a-hold-shows-a-hidden-float-and-opens-a-minimised-window
  (with-manage-config
    (loop for (option connector) in '((:release "DP-1") (:bring "DP-2"))
          do (dolist (kind '(:float :minimised))
               (multiple-value-bind (wm seat a x)
                   (apply #'behind-hold-wm 2 '(("DP-1" "here"))
                          (and (eq kind :minimised) '(("web" "DP-1"))))
                 (declare (ignore a))
                 (let ((web (find-context wm "web")))
                   (ecase kind
                     (:float (add-floats (cell-of wm web "DP-1") (floats-in-box x))
                      (setf (context-floats-shown-p web) nil))
                     (:minimised (minimise-item wm (cell-of wm web "DP-1") x)))
                   (let ((*jump-behind-hold* option))
                     (run-command wm #'focus-window x))
                   (let ((cell (cell-of wm web connector)))
                     (is (equal (list x connector) (keyboard-on wm seat)) "~A ~A" option kind)
                     (is (eq (eq kind :float)
                             (and (floating-entry (cell-floating cell) x) t))
                         "~A ~A: its layer" option kind)
                     (is-true (context-floats-shown-p web) "~A ~A: the floats" option kind)
                     (is (null (cell-suppressed-windows cell)) "~A ~A" option kind))))))))

(test a-released-hold-leaves-no-window-in-the-history-that-was-passed-through
  ;; DP-2 would show :B of the shared context once released
  (with-manage-config
    (multiple-value-bind (wm seat a x) (behind-hold-wm 2 '(("DP-2" "other")) '("web" "DP-2"))
      (let ((b (first (adopted-windows :b)))
            (w (first (adopted-windows :w)))
            (far (cell-of wm "web" "DP-2"))
            (near (cell-of wm "here" "DP-1")))
        (register-also wm b)
        (register-also wm w)
        ;; DP-1 follows, to "web", and its window there is passed through too
        (tile-last (cell-of wm "web" "DP-1") w)
        (tile-last (cell-of wm "here" "DP-2") b)
        (focus-in-order seat (cell-of wm "web" "DP-1") (list w))
        (focus-in-order seat (cell-of wm "here" "DP-2") (list b))
        (focus-in-order seat near (list a) wm)
        (let ((*jump-behind-hold* :release))
          (run-command wm #'focus-window x))
        (is (equal (list x a b w) (mapcar #'occurrence-window (seat-stored-history seat))))
        (is (eq far (seat-stored-cell seat)))
        (is (equal '("DP-2" "DP-1") (mapcar #'monitor-connector (wm-monitors wm))))))))

(test a-jump-to-the-context-named-goes-there-though-the-held-context-shows-the-window
  ;; :X is in both contexts on DP-1
  (with-manage-config
    (loop for (option connector . shown) in '((:release "DP-1" ("web" nil) ("web" nil))
                                              (:bring "DP-2" ("here" "here") ("web" nil)))
          do (multiple-value-bind (wm seat a x)
                 (behind-hold-wm 2 '(("DP-1" "here")) '("web" "DP-1") '("here" "DP-1"))
               (declare (ignore a))
               (let ((*jump-behind-hold* option))
                 (run-command wm #'focus-window x "web"))
               (is (equal (list x connector) (keyboard-on wm seat)) "~A" option)
               (is (equal shown (context-names-on wm)) "~A" option)
               (is (equal '("DP-1") (holds-on wm "here" x)) "~A" option)
               (is (equal (list connector) (holds-on wm "web" x)) "~A" option)))))

(test a-jump-into-a-hidden-pad-is-not-refused-with-every-display-held
  (with-manage-config
    (multiple-value-bind (wm seat) (pad-keyboard-wm '(("DP-1" "here") ("DP-2" "other")))
      (setf (pad-shown-p wm) nil)
      (is (null (command-warnings wm #'focus-window (called wm :p) "pad")))
      (is (equal (list (called wm :p) "DP-1") (keyboard-on wm seat))))))

(test a-jump-to-a-display-that-is-away-is-refused-while-the-others-are-held
  ;; DP-2 follows, but is not connected, and what it has has not moved yet
  (with-manage-config
    (multiple-value-bind (wm) (pad-keyboard-wm '(("DP-1" "here")) '("web" "DP-2"))
      (leave-hosted wm "DP-2" nil)
      (is-refused-unchanged wm "All outputs held" #'raise-or-run "app" "false" :show))))

(test raise-or-run-within-a-shown-pad-summons-nothing
  (with-manage-config
    (multiple-value-bind (wm seat x) (pad-keyboard-wm '())
      (add-floats (cell-of wm "pad" "DP-1") (floats-in-box x))
      (let ((summoner (summoner-of wm)))
        (run-command wm #'raise-or-run "app" "false" :show)
        (is (equal (list x "DP-1") (keyboard-on wm seat)))
        (is (equal summoner (summoner-of wm)))))))

(defun pad-keyboard-wm (held &rest places)
  "A BEHIND-HOLD-WM of two displays, HELD and PLACES, with the keyboard on :P of \"pad\", shown
on DP-1: (values WM SEAT X)."
  (multiple-value-bind (wm seat a x) (apply #'behind-hold-wm 2 held places)
    (declare (ignore a))
    (let ((p (first (adopted-windows :p)))
          (pad (ensure-pad "pad" wm)))
      (register-also wm p)
      (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
      (summon-pad pad seat wm p)
      (values wm seat x))))

(test raise-or-run-from-a-pad-hides-it-only-for-a-jump-to-its-display
  ;; (OPTION HELD PLACE DISPLAY OPEN): :X is in the cell of "web" on PLACE, DISPLAY is where it
  ;; then has the keyboard, NIL when the jump is refused, and OPEN whether the pad on DP-1 stays.
  (with-manage-config
    (loop for (option held place display open)
            in '((:release (("DP-1" "here")) "DP-1" "DP-1" nil)
                 (:release (("DP-1" "here") ("DP-2" "other")) "DP-1" "DP-1" nil)
                 (:release (("DP-2" "other")) "DP-2" "DP-2" t)
                 (:bring (("DP-1" "here")) "DP-1" "DP-2" t)
                 (:bring (("DP-1" "here") ("DP-2" "web")) "DP-1" "DP-2" t)
                 (:bring (("DP-2" "other")) "DP-2" "DP-1" nil)
                 (:bring (("DP-1" "here") ("DP-2" "other")) "DP-1" nil t)
                 (:refuse (("DP-1" "here")) "DP-1" nil t)
                 (:refuse (("DP-2" "other")) "DP-2" nil t))
          do (multiple-value-bind (wm seat x) (pad-keyboard-wm held (list "web" place))
               (let ((*jump-behind-hold* option))
                 (if display
                     (run-command wm #'raise-or-run "app" "false" :show)
                     (is-refused-unchanged wm "held" #'raise-or-run "app" "false" :show)))
               (is (eq open (and (pad-shown-flag-of wm "DP-1") t))
                   "~A ~A ~A: the pad" option held place)
               (when display
                 (is (equal (list x display) (keyboard-on wm seat))
                     "~A ~A ~A: the keyboard" option held place))))))

(test raise-or-run-from-a-pad-goes-by-the-display-the-window-is-focused-on
  ;; (PLACES FOCUSED DISPLAY OPEN): the keyboard is in the pad on DP-1, the display FOCUSED
  ;; the one used last, and :X is in the cells of the current context on PLACES.
  (with-manage-config
    (loop for (places focused display open)
            in '((("DP-2") "DP-1" "DP-2" t)
                 (("DP-1" "DP-2") "DP-1" "DP-1" nil)
                 ;; the pad is the keyboard's, whichever display was used last
                 (("DP-1") "DP-2" "DP-1" nil)
                 (("DP-1" "DP-2") "DP-2" "DP-2" t))
          do (multiple-value-bind (wm seat x)
                 (apply #'pad-keyboard-wm '()
                        (loop for place in places collect (list "here" place)))
               (when (equal focused "DP-2")
                 (use-other-display wm))
               (is (equal (list (called wm :p) "DP-1") (keyboard-on wm seat))
                   "fixture: keyboard")
               (run-command wm #'raise-or-run "app" "false" :show)
               (is (equal (list x display) (keyboard-on wm seat))
                   "~A ~A: the keyboard" places focused)
               (is (eq open (and (pad-shown-flag-of wm "DP-1") t))
                   "~A ~A: the pad" places focused)))))

(test raise-or-run-from-a-pad-goes-by-where-another-pad-shows-the-window
  ;; "second" travels: hidden, it comes to the display of the keyboard and takes the place of
  ;; the pad there; shown on DP-2, it stays there and covers nothing.
  (dolist (shown '(nil t))
    (let ((*pads* '()))
      (define-pad "second" :app-id "app" :command "false")
      (multiple-value-bind (wm seat x) (pad-keyboard-wm '())
        (let ((pad (current-pad-of wm "DP-1"))
              (second (ensure-pad "second" wm)))
          (add-floats (cell-of wm second "DP-2") (floats-in-box x))
          (when shown
            (show-on wm second "DP-2"))
          (run-command wm #'raise-or-run "app" "false" :show)
          (is (equal (list x (if shown "DP-2" "DP-1")) (keyboard-on wm seat))
              "~A: the keyboard" shown)
          (is (eq (if shown pad second) (current-pad-of wm "DP-1")) "~A: the pad" shown)
          (is-true (pad-shown-flag-of wm "DP-1") "~A: shown" shown))))))

(test raise-or-run-from-a-pad-hides-it-before-anything-is-focused
  ;; The order the switcher offers later: :W, which the switch focuses on the way to :X, is
  ;; more recent than the pad's :P.
  (with-manage-config
    (multiple-value-bind (wm seat x) (pad-keyboard-wm '() '("web" "DP-1"))
      (let ((w (first (adopted-windows :w)))
            (p (called wm :p)))
        (register-also wm w)
        (tile-last (cell-of wm "web" "DP-1") w)
        (focus-in-order seat (cell-of wm "web" "DP-1") (list w))
        (focus-in-order seat (cell-of wm "pad" "DP-1") (list p) wm)
        (run-command wm #'raise-or-run "app" "false" :show)
        (is (equal (list x w p)
                   (subseq (mapcar #'occurrence-window (seat-stored-history seat)) 0 3)))))))

(test raise-or-run-from-a-pad-keeps-it-for-a-window-it-switches-to-on-another-display
  (with-manage-config
    (multiple-value-bind (wm seat x) (pad-keyboard-wm '() '("web" "DP-2"))
      (run-command wm #'raise-or-run "app" "false" :show)
      (is (equal (list x "DP-2") (keyboard-on wm seat)))
      (is-true (pad-shown-flag-of wm "DP-1")))))

(test raise-or-run-leaves-a-pad-shown-that-the-keyboard-is-not-in
  ;; on the display of the window asked for, the keyboard in the base below it
  (with-manage-config
    (multiple-value-bind (wm seat a x) (behind-hold-wm 2 '() '("web" "DP-1"))
      (show-on wm (ensure-pad "pad" wm) "DP-1")
      (is (equal (list a "DP-1") (keyboard-on wm seat)) "fixture: keyboard")
      (run-command wm #'raise-or-run "app" "false" :show)
      (is (equal (list x "DP-1") (keyboard-on wm seat)))
      (is-true (pad-shown-flag-of wm "DP-1")))))

(test raise-or-run-leaves-a-pad-shown-when-it-jumps-into-a-hidden-pad
  ;; on DP-2, so the pad on DP-1 covers nothing and is not hidden first
  (with-manage-config
    (multiple-value-bind (wm seat x) (pad-keyboard-wm '())
      (add-floats (cell-of wm (ensure-pad "second" wm) "DP-2") (floats-in-box x))
      (run-command wm #'raise-or-run "app" "false" :show)
      (is (equal (list x "DP-2") (keyboard-on wm seat)))
      (is-true (pad-shown-flag-of wm "DP-1")))))

(test raise-or-run-from-a-pad-hides-it-for-a-hidden-pin
  (with-manage-config
    (multiple-value-bind (wm seat x) (pad-keyboard-wm '())
      (setf (tier-shown-p :pinned wm) nil)
      (add-floats (cell-of wm (pinned-context wm) "DP-1") (floats-in-box x))
      (run-command wm #'raise-or-run "app" "false" :show)
      (is-false (pad-shown-flag-of wm "DP-1"))
      (is (equal (list x "DP-1") (keyboard-on wm seat))))))

(test a-refusal-names-a-display-without-a-connector-and-a-context-without-a-name
  (destructuring-bind (x y) (adopted-windows :x :y)
    (let ((wm (register-windows
               (make-test-wm :area '(0 0 100 100) :tree (list 'share-h nil y)
                             :contexts (list (list :tree (list 'share-h nil x))))
               x y))
          (*jump-behind-hold* :refuse))
      (run-command wm #'toggle-hold)
      (is-refused-unchanged wm "The display is held on context 1" #'focus-window x))))

(test a-refusal-names-the-held-context-by-its-own-position
  ;; unnamed, and held on a display that is not the focused one
  (with-manage-config
    (multiple-value-bind (wm seat a x) (behind-hold-wm 2 '(("DP-2" "other")) '("web" "DP-2"))
      (declare (ignore seat a))
      (setf (orrery.wm::context-name (find-context wm "other")) nil)
      (let ((*jump-behind-hold* :refuse))
        (is-refused-unchanged wm "DP-2 is held on context 3" #'focus-window x)))))

(test a-release-is-not-refused-while-the-window-s-display-waits-for-its-identity
  ;; Every connected display is held, DP-2 among those that are not: released first and
  ;; switched after, the switch would be refused with the hold already gone.
  (with-manage-config
    (multiple-value-bind (wm seat a x)
        (behind-hold-wm 2 '(("DP-1" "here") ("DP-2" "other")) '("web" "DP-2"))
      (declare (ignore a))
      (remove-outputs wm '("DP-2"))
      (leave-hosted wm "DP-2" nil)
      (announce wm "DP-2")
      (let ((*jump-behind-hold* :release))
        (is (null (command-warnings wm #'focus-window x))))
      (identify wm "DP-2")
      (is (equal (list x "DP-2") (keyboard-on wm seat))))))

(test an-unknown-value-of-the-option-is-an-error-and-changes-nothing
  (with-manage-config
    (multiple-value-bind (wm seat a x) (behind-hold-wm 2 '(("DP-1" "here")) '("web" "DP-1"))
      (declare (ignore seat a))
      (let ((*jump-behind-hold* :sometimes)
            (before (owned-state wm)))
        (signals error (run-command wm #'focus-window x))
        (is (equal before (owned-state wm)))))))
