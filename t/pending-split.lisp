;;;; The pending split (IMP-205): the strip on the side of the focused window that the
;;;; next new window takes, drawn while it would, and cancelled by the same split again.

(in-package #:orrery/tests)

(def-suite* pending-split :in :unit)

(defparameter *split-colour* #x8ec07c80)

(defmacro with-split-style ((&key (width 12)) &body body)
  "Run BODY with the global style one that draws a pending split WIDTH wide in
*SPLIT-COLOUR*, and nothing else."
  `(with-saved-style
     (setf *style* (test-style :split-width ,width :split-colour *split-colour*))
     ,@body))

(defun split-strip-wm (&key (tiles '(share-h () a b)) floats (focus '(a)))
  "An 800 by 600 WM that tiles TILES and floats FLOATS, items, in *FLOAT-BOX*, its seat
having focused FOCUS, the most recent last: literals over the names a, b, c, f and g."
  (let ((by-name (windows-by-name 'a 'b 'c 'f 'g)))
    (flet ((named (form) (sublis by-name form)))
      (wm-with-output (make-test-wm :tree (named tiles) :focus (named focus)
                                    :floating (apply #'floats-in-box
                                                     (mapcar #'list (named floats))))
                      :out 800 600))))

(defun refocus (wm window)
  "Give WM's primary seat the focus on WINDOW in the current cell."
  (setf (seat-focus (wm-seat wm) (presented-cell wm)) window))

(defun split-strips (wm)
  "(edge x y width height) of each strip WM draws for a pending split, once arranged."
  (arranged wm)
  (loop for item in (chrome-of-kind :split (desired-chrome-of wm))
        for (nil edge) = (chrome-item-key item)
        for (nil x y) = (chrome-item-origin item)
        collect (list edge x y (chrome-item-width item) (chrome-item-height item))))

(defun right-strip-of (wm window &optional (width 12))
  "What SPLIT-STRIPS answers for a split to the right of WINDOW, WIDTH wide, where WM's
current cell places it, once arranged."
  (arranged wm)
  (destructuring-bind (x y w h)
      (rect-form (placement-rect (plan-placement (on-screen-plan wm) window)))
    (list (list :right (- (+ x w) width) y width h))))

(defun focused-after (wm command)
  "WM's focused window, once COMMAND has run."
  (run-command wm command)
  (primary-focus wm))

;;; The strip

(test a-split-draws-one-strip-inside-that-side-of-the-focused-window
  (with-split-style ()
    (loop for (command . strip) in '((split-left :left 0 0 12 600)
                                     (split-right :right 388 0 12 600)
                                     (split-up :top 0 0 400 12)
                                     (split-down :bottom 0 588 400 12))
          do (let ((wm (split-strip-wm)))
               (is (null (split-strips wm)))
               (run-command wm command)
               (is (equal (list strip) (split-strips wm)) "~S" command)))))

(test a-split-strip-takes-the-styles-colour-and-is-raised-with-the-outlines
  (with-split-style ()
    (let ((wm (split-strip-wm)))
      (run-command wm #'split-right)
      (arranged wm)
      (let ((items (desired-chrome-of wm)))
        (is (equal (list *split-colour*)
                   (step-colours (chrome-item-picture
                                  (first (chrome-of-kind :split items))))))
        (is (equal '((:raise-chrome (:split :right))) (outline-operations items)))))))

(test a-split-strip-covers-at-most-half-the-window-and-none-at-width-0
  (with-split-style (:width 300)
    (let ((wm (split-strip-wm)))
      (run-command wm #'split-right)
      (is (equal '((:right 200 0 200 600)) (split-strips wm)))))
  (with-split-style (:width 0)
    (let ((wm (split-strip-wm)))
      (run-command wm #'split-right)
      (is (null (split-strips wm))))))

(test a-split-strip-shows-in-a-float-and-in-a-floating-container
  (with-split-style ()
    (dolist (floats '((f) ((share-h () f g))))
      (let* ((wm (split-strip-wm :floats floats :focus '(a f)))
             (f (focused-after wm #'split-right)))
        (is (equal (right-strip-of wm f) (split-strips wm)) "~S" floats)))))

(test a-split-strip-shows-on-a-window-in-an-embed
  (with-split-style ()
    (let* ((by-name (windows-by-name 'a 'b 'x 'y))
           (wm (host-wm :tree (sublis by-name '(share-h () a b))
                        :home (sublis by-name '(share-v () x y))
                        :focus (sublis by-name '(a x))))
           (x (focused-after wm #'split-right)))
      (is (equal (right-strip-of wm x) (split-strips wm))))))

;;; When it shows

(test a-split-strip-shows-only-while-the-next-window-would-take-the-split
  (with-split-style ()
    (let* ((wm (split-strip-wm :floats '(f)))
           (a (focused-after wm #'split-right))
           (b (second (tree-windows (cell-tree (presented-cell wm)))))
           (f (first-float wm)))
      (dolist (elsewhere (list b f))
        (refocus wm elsewhere)
        (is (null (split-strips wm)))
        (refocus wm a)
        (is (equal (right-strip-of wm a) (split-strips wm)))))))

(test a-split-strip-goes-when-a-window-arrives
  (with-split-style ()
    (let ((wm (split-strip-wm))
          (*new-window-policy* :after-focused))
      (run-command wm #'split-right)
      (run-command wm #'place-in-context wm (wm-seat wm) (adopted-windows :n)
                   (current-context wm) :follow t)
      (is (null (split-strips wm))))))

(test a-split-strip-is-hidden-while-a-pin-has-the-keyboard
  (with-split-style ()
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :area '(0 0 800 600)))
             (seat (wm-seat wm)))
        (run-command wm #'split-right)
        (is (= 1 (length (split-strips wm))))
        (take-focus seat (pinned-window wm) wm)
        (is (null (split-strips wm)))
        (take-focus seat a wm)
        (is (= 1 (length (split-strips wm))))))))

(test a-split-strip-shows-on-the-pin-or-pad-window-that-has-the-keyboard
  (with-split-style ()
    (dolist (role '(:pinned :pad))
      (destructuring-bind (a) (adopted-windows :a)
        (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                                :area '(0 0 800 600)))
               (seat (wm-seat wm))
               (context (ecase role
                          (:pinned (pinned-context wm))
                          (:pad (summon-pad (find-context wm "pad") seat wm)))))
          (take-focus seat (first (cell-windows (context-cell context))) wm)
          (run-command wm #'split-right)
          (is (equal '(:right) (mapcar #'first (split-strips wm))) "~S" role)
          (take-focus seat a wm)
          (is (null (split-strips wm)) "~S" role))))))

;;; Cancelling

(defun hint-after-commands (wm &rest commands)
  "The side of the insertion hint in WM's current cell after COMMANDS, or NIL."
  (dolist (command commands)
    (run-command wm command))
  (second (hint-data (cell-hint (presented-cell wm)))))

(test the-same-split-again-cancels-it-and-another-side-replaces-it
  (is (null (hint-after-commands (split-strip-wm) 'split-right 'split-right)))
  (is (eq :right (hint-after-commands (split-strip-wm)
                                      'split-right 'split-right 'split-right)))
  (is (eq :left (hint-after-commands (split-strip-wm) 'split-right 'split-left))))

(test the-same-split-of-another-window-moves-it
  (let* ((wm (split-strip-wm))
         (b (second (tree-windows (cell-tree (presented-cell wm))))))
    (run-command wm #'split-right)
    (refocus wm b)
    (run-command wm #'split-right)
    (is (equal (list b :right) (hint-data (cell-hint (presented-cell wm)))))))

(test the-same-split-again-cancels-it-in-an-embed
  (let ((wm (host-wm :home '(share-v () x y) :focus '(a x))))
    (run-command wm #'split-right)
    (is (equal '(x :right) (hint-data (cell-hint (home-cell wm)))))
    (run-command wm #'split-right)
    (is (null (cell-hint (home-cell wm))))))

(test the-function-split-never-cancels
  (flet ((right () (split :right)))
    (is (eq :right (hint-after-commands (split-strip-wm) #'right #'right)))))

;;; SL-046: what arrives on a pending split follows the strip's column rule

(test what-arrives-on-a-split-down-a-strip-follows-the-column-rule
  (with-column-rule ('share-v)
    (let* ((*new-window-policy* :after-focused)
           (by-name (windows-by-name 'a 'b 'x))
           (a (cdr (assoc 'a by-name)))
           (b (cdr (assoc 'b by-name)))
           (x (cdr (assoc 'x by-name)))
           (expected '(run-h (:column-rule tabbed) (tabbed () a x) b)))
      (flet ((arrival-wm (&key (tree '(run-h (:column-rule tabbed) a b))
                               (focus '(a)) contexts)
               (let ((wm (make-test-wm
                          :tree (sublis by-name tree)
                          :focus (windows-named focus by-name)
                          :contexts
                          (loop for (name ct-tree ct-focus) in contexts
                                collect (list :name name
                                              :tree (sublis by-name ct-tree)
                                              :focus (windows-named ct-focus
                                                                    by-name))))))
                 (register-windows wm a b x))))
        ;; a new window, through place-in-context as adoption does
        (let ((wm (arrival-wm)))
          (run-command wm #'split-down)
          (run-command wm #'place-in-context wm (wm-seat wm) (list x)
                       (current-context wm) :follow t)
          (is (equal expected
                     (named-by-proxy (list a b x) (cell-form wm)))))
        ;; a paste after cut-windows and after copy-windows
        (dolist (take (list #'cut-windows #'copy-windows))
          (let* ((wm (arrival-wm
                      :tree '(share-h () x) :focus '(x)
                      :contexts '(("dest" (run-h (:column-rule tabbed) a b) (a)))))
                 (dest (find-context wm "dest")))
            (run-command wm take)
            (run-command wm #'switch-context "dest")
            (run-command wm #'focus-window a)
            (run-command wm #'split-down)
            (run-command wm #'paste-windows)
            (is (equal expected
                       (named-by-proxy
                        (list a b x)
                        (tree-form (cell-tree (context-cell dest))))))))
        ;; items sent from another context by move-to-context
        (let* ((wm (arrival-wm
                    :tree '(share-h () x) :focus '(x)
                    :contexts '(("dest" (run-h (:column-rule tabbed) a b) (a)))))
               (dest (find-context wm "dest"))
               (source (current-context wm)))
          (run-command wm #'switch-context "dest")
          (run-command wm #'focus-window a)
          (run-command wm #'split-down)
          (run-command wm #'switch-context source)
          (run-command wm #'move-to-context dest)
          (is (equal expected
                     (named-by-proxy
                      (list a b x)
                      (tree-form (cell-tree (context-cell dest)))))))))))
