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
      (is (request-error-named-p
           :bad-arguments
           (validate-request (make-request :command "focus-output" :arguments '(""))
                             table))))))

;;; focus-output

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
  (multiple-value-bind (wm seat near far a b)
      (focused-window-wm :contexts '((:name "web")))
    (declare (ignore seat far b))
    (hold wm "web" "DP-2")
    (run-command wm #'move-to-output :next)
    (is (null (cell-windows near)))
    (is (equal (list a) (cell-windows (cell-of wm "web" "DP-2"))))))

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
