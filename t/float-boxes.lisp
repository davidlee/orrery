;;;; Where a float's box lives (IMP-094): each occurrence has its own, and the
;;;; window remembers the box of the last one that went, for its next float.

(in-package #:orrery/tests)

(def-suite* float-boxes :in :unit)

(defun float-again (wm window context)
  "Float WINDOW, a tile of CONTEXT, there; return its box as a list."
  (toggle-floating-in-cell wm (current-seat wm) (list window) (cell-of wm context))
  (floating-box-form wm context window))

(defmacro with-two-contexts ((wm home other a f &rest arguments) &body body)
  "Run BODY with WM, whose current context HOME tiles the window A and whose context
OTHER, named \"other\", tiles X, each with ARGUMENTS' share of the float F:
:home and :other, each :FLOATS (the default), :TILES or NIL."
  (destructuring-bind (&key ((:home in-home) :floats) ((:other in-other) :floats)) arguments
    `(with-zero-style
       (destructuring-bind (,a ,f x) (adopted-windows :a :f :x)
         (flet ((holding (how window)
                  (list :tree (list* 'share-h nil window (when (eq :tiles how) (list ,f)))
                        :focus (list window)
                        :floating (when (eq :floats how) (floats-in-box ,f)))))
           (let* ((,wm (apply #'make-test-wm
                              :area '(0 0 100 100)
                              :contexts (list (list* :name "other" (holding ,in-other x)))
                              (holding ,in-home ,a)))
                  (,home (current-context ,wm))
                  (,other (find-context ,wm "other")))
             (declare (ignorable ,home ,other))
             (register-windows ,wm ,a ,f x)
             ,@body))))))

(test a-window-floating-in-two-contexts-is-moved-in-one-and-stays-put-in-the-other
  (with-two-contexts (wm home other a f)
    (move-float wm home f)
    (is (equal *moved-box* (floating-box-form wm home f)))
    (is (equal *float-box* (floating-box-form wm other f)))))

(test a-tile-has-no-box-though-its-window-floats-elsewhere
  (with-two-contexts (wm home other a f :other :tiles)
    (is (equal *float-box* (floating-box-form wm home f)))
    (is (null (floating-box-form wm other f)))))

(test a-float-tiled-and-floated-again-returns-to-the-box-it-was-moved-to
  (with-two-contexts (wm home other a f :other nil)
    (move-float wm home f)
    (toggle-floating-in-cell wm (current-seat wm) (list f) (cell-of wm home))
    (is (null (floating-form (cell-of wm home))) "fixture: it was not tiled")
    (is (equal *moved-box* (float-again wm f home)))))

(test a-first-float-in-a-second-context-starts-from-the-windows-last-box
  ;; however the last float went: tiled, detached, or with its context
  (loop for (how leave) in `(("tiled" ,(lambda (wm home f)
                                         (toggle-floating-in-cell
                                          wm (current-seat wm) (list f) (cell-of wm home))))
                             ("detached" ,(lambda (wm home f)
                                            (detach-from-context wm (list f) home)))
                             ("removed with its context"
                              ,(lambda (wm home f)
                                 (declare (ignore f))
                                 (remove-context wm home))))
        do (with-two-contexts (wm home other a f :other :tiles)
             (move-float wm home f)
             (warnings-from (lambda () (funcall leave wm home f)))
             (is (equal *moved-box* (float-again wm f other)) "~A" how))))

(test a-first-float-while-the-window-still-floats-elsewhere-lifts-its-tile
  ;; no float of it has gone yet, so there is no box to remember
  (with-two-contexts (wm home other a f :other :tiles)
    (let* ((plan (fresh-plan wm (cell-of wm other)))
           (lifted (rect-form (lifted-box (plan-placement plan f) (plan-area plan)
                                          (plan-style plan)))))
      (is (equal lifted (float-again wm f other)))
      (is (equal *float-box* (floating-box-form wm home f))))))

(test a-float-moves-between-contexts-with-its-own-box-not-the-remembered-one
  (with-two-contexts (wm home other a f :other nil)
    (toggle-floating-in-cell wm (current-seat wm) (list f) (cell-of wm home))
    (float-again wm f home)
    (move-float wm home f)
    (is (eq :moved (move-window-to-cell wm (current-seat wm) f
                                        (cell-of wm other) (cell-of wm home))))
    (is (equal *moved-box* (floating-box-form wm other f)))))

(test a-float-keeps-its-box-when-pinned-and-when-unpinned
  (with-two-contexts (wm home other a f :other nil)
    (move-float wm home f)
    (user-focus (current-seat wm) f wm)
    (run-command wm #'pin)
    (is (equal *moved-box* (floating-box-form wm (pinned-context wm) f)))
    (move-float wm (pinned-context wm) f '(0 0 1/2 1/2))
    (warnings-from (lambda ()
                     (run-command wm #'move-window f home (pinned-context wm))))
    (is (equal '(0 0 1/2 1/2) (floating-box-form wm home f)))))

(test a-float-keeps-its-box-when-sent-to-a-pad
  (with-two-contexts (wm home other a f :other nil)
    (let ((*pads* '()))
      (move-float wm home f)
      (user-focus (current-seat wm) f wm)
      (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
      (is (equal *moved-box* (floating-box-form wm (find-context wm "notes") f))))))

(test each-box-of-a-window-survives-a-restart-and-so-does-the-remembered-one
  (let ((wm (restored-wm
             (saved-state-named
              (list (context-literal :id "cxa" :ordinal 1
                                     :tree (container-literal "ka2" '("a"))
                                     :floating (entries-named "f"))
                    (context-literal :id "cxb" :ordinal 2
                                     :tree (container-literal "kb2" '("b"))
                                     :floating (entries-named "f" "g")))
              (loop for name in '("a" "b" "f" "g")
                    collect (list name :box *float-box*)))
             '("a" "b" "f" "g"))))
    (flet ((named (wm name)
             (find (identifier-named name) (wm-windows wm)
                   :key #'window-identifier :test #'equal)))
      (with-zero-style
        (move-float wm (find-context wm 1) (named wm "f"))
        (move-float wm (find-context wm 2) (named wm "g"))
        (toggle-floating-in-cell wm (current-seat wm) (list (named wm "g"))
                                    (cell-of wm (find-context wm 2)))
        (let ((after (restarted wm)))
          (is (equal *moved-box* (floating-box-form after 1 (named after "f"))))
          (is (equal *float-box* (floating-box-form after 2 (named after "f"))))
          (is (equal *moved-box*
                     (float-again after (named after "g") (find-context after 2)))
              "the window forgot its last box"))))))

;;; What opens from a lone float (IMP-204)

(defmacro with-gap-style ((gap) &body body)
  "Run BODY with the global style all zero but for an inner gap of GAP."
  `(with-zero-style
     (setf *style* (make-style :inner-gap ,gap))
     ,@body))

(defun float-tiles (wm)
  "The tile of each float of WM's current cell, in stored order, as (x y width height)."
  (let ((cell (presented-cell wm)))
    (mapcar (lambda (entry)
              (rect-form (floating-tile (child-box entry) (monitor-area (focused-monitor wm) wm)
                                        (floating-style *style*))))
            (cell-floating cell))))

(test a-window-opened-from-a-float-has-its-size-and-the-styles-gap-beside-it
  (with-gap-style (10)
    (let ((wm (float-tree-wm 'p '(p))))
      (move-float wm (current-context wm) 'p '(1/8 1/4 1/4 1/4))
      (adopted-into wm)
      (is (equal '((100 150 200 150) (310 150 200 150)) (float-tiles wm))))))

(test a-window-opened-from-a-float-keeps-the-styles-gap-with-the-contexts-gaps-closed
  (with-gap-style (10)
    (let ((wm (float-tree-wm 'p '(p))))
      (move-float wm (current-context wm) 'p '(1/8 1/4 1/4 1/4))
      (setf (context-style-changes (current-context wm)) (toggled-gaps '() *style*))
      (adopted-into wm)
      (is (equal '((100 150 200 150) (310 150 200 150)) (float-tiles wm))))))

;;; Dialogs: new windows that open as floats (IMP-260)

(defun dialog-wm (&key (tree '(share-h () x y)))
  "An 800 by 600 WM whose cell tiles TREE, its focus on Y."
  (wm-with-output (make-test-wm :tree tree :focus '(y)) :out 800 600))

(defun arriving-dialog (wm &key (parent 'x) remembered minimised-p)
  "The window n, new and with PARENT, after one adoption of WM. It last floated in
REMEMBERED, a rect, when given, and its client asked to be minimised when MINIMISED-P.
Second, the requests that sent (ADOPT-WINDOWS)."
  (let ((new (make-window (make-instance 'rwm:river-window-v1) :n-node 'n)))
    (setf (window-parent new) parent
          (orrery.wm::window-remembered-box new) remembered
          (orrery.wm::window-minimize-requested-p new) minimised-p)
    (register-also wm new)
    (let ((sent (adopt-windows wm)))
      (values new sent))))

(defun size-reported (wm window width height)
  "The requests WM sends when river reports WINDOW's size, WIDTH by HEIGHT."
  (requests-sent '((:manage-dirty . rwm:river-window-manager-v1-manage-dirty))
                 (lambda ()
                   (deliver-window-event wm 'rwm:river-window-v1-dimensions window
                                         width height))))

(defun opened-dialog (wm &rest arguments &key (size '(400 300)) &allow-other-keys)
  "ARRIVING-DIALOG of WM with ARGUMENTS, after its client took SIZE, (width height), and
the adoption that follows. Second, the requests both adoptions sent."
  (multiple-value-bind (new sent)
      (apply #'arriving-dialog wm (alexandria:remove-from-plist arguments :size))
    (apply #'size-reported wm new size)
    (values new (append sent (adopt-windows wm)))))

(defun floats-bottom-up (wm cell)
  "The windows floating in CELL as a fresh plan stacks them, the lowest first."
  (let ((floats (mapcan #'item-windows (mapcar #'child-item (cell-floating cell)))))
    (remove-if-not (lambda (window) (member window floats))
                   (mapcar #'car (plan-windows (fresh-plan wm cell))))))

(defmacro with-dialogs ((&optional (floats-p ''dialog-p)) &body body)
  "Run BODY under the zero style with FLOATS-P deciding which new windows float."
  `(with-zero-style
     (let ((*new-window-floats-p* ,floats-p))
       ,@body)))

(test a-new-window-with-a-parent-floats-centred-on-it-and-has-the-focus
  (with-dialogs ()
    (let* ((wm (dialog-wm))
           (new (opened-dialog wm)))
      (is (equal '(share-h () x y) (cell-form wm)))
      (is (equal '((0 150 400 300)) (float-tiles wm)))
      (is (eq new (primary-focus wm))))))

(test a-new-window-without-a-parent-is-tiled
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (opened-dialog wm :parent nil)
      (is (null (float-tiles wm))))))

(test a-dialog-opens-at-the-size-it-last-floated-at
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (arriving-dialog wm :remembered (rect 0 0 1/4 1/4))
      (is (equal '((100 225 200 150)) (float-tiles wm))))))

(test a-dialog-is-hidden-until-its-client-has-chosen-a-size-and-opens-at-that
  (with-dialogs ()
    (let* ((wm (dialog-wm))
           (new (arriving-dialog wm))
           (proxy (window-proxy new)))
      (is (equal (list proxy) (first-proposals (arranged wm))))
      (is-true (hidden-p (rendered wm) new))
      (adopt-windows wm)
      (is (null (float-tiles wm)) "it did not wait for the answer")
      (is (eq 'y (primary-focus wm)))
      (is (equal '(:manage-dirty) (mapcar #'first (size-reported wm new 200 100)))
          "river follows a size with no manage sequence of its own")
      (adopt-windows wm)
      (is (equal '((100 250 200 100)) (float-tiles wm)))
      (is (eq new (primary-focus wm)))
      (is (null (size-reported wm new 220 100)) "a placed window asks for nothing"))))

(test a-dialogs-frame-is-added-around-the-size-its-client-chose
  (with-dialogs ()
    (setf *style* (test-style :inner-gap 10 :rings '((2 0 0))))
    (let* ((wm (dialog-wm))
           (new (opened-dialog wm :size '(200 100)))
           (placed (plan-placement (fresh-plan wm) new)))
      (is (equal '(200 100) (cddr (rect-form (placement-rect placed))))))))

(test a-dialog-larger-than-the-area-is-held-to-it
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (opened-dialog wm :size '(1000 100))
      (is (equal '((0 250 800 100)) (float-tiles wm))))))

(test a-dialog-minimised-while-it-waits-is-placed-minimised
  (with-dialogs ()
    (let* ((wm (dialog-wm))
           (new (arriving-dialog wm)))
      (act-on-minimise wm new)
      (size-reported wm new 200 100)
      (adopt-windows wm)
      (is-true (minimised-in-p wm (current-context wm) new))
      (is (eq 'y (primary-focus wm))))))

(test a-dialog-a-claim-names-waits-for-its-size-and-then-settles-the-claim
  (with-dialogs ()
    (with-claim-wm (wm now)
      (let ((web (find-context wm "web"))
            (ran '()))
        (orrery.wm::add-window-claim :n (constantly t) web
                                     :wm wm :lifetime 100
                                     :callback (lambda (window) (push window ran)))
        (let ((new (arriving-dialog wm :parent :none)))
          (is (null ran))
          (is-false (placed-in-p wm web new))
          (size-reported wm new 200 100)
          (adopt-windows wm)
          (is-true (placed-in-p wm web new))
          (is (equal (list new) ran)))))))

(test a-dialog-with-no-wake-for-its-token-still-waits-for-its-size
  (with-dialogs ()
    (with-claim-wm (wm now)
      (held-window-claim wm :notes)
      (let ((new (arriving-window wm "foot")))
        (setf (window-parent new) :none)
        (close-wakes (wm-wakes wm))
        (adopt-at wm now)
        (is-true (waiting-p wm new))))))

(test a-dialog-whose-parent-is-not-shown-is-centred-on-the-area
  (with-dialogs ()
    (loop for (why tree parent) in '(("in no cell" (share-h () x y) z)
                                     ("minimised" (share-h () (:minimised x) y) x))
          do (let ((wm (dialog-wm :tree tree)))
               (opened-dialog wm :parent parent)
               (is (equal '((200 150 400 300)) (float-tiles wm)) "~A" why)))))

(test a-dialog-of-a-window-in-a-pad-or-pinned-opens-over-it-and-has-the-focus
  (with-dialogs ()
    (loop for place in '(:pad :pin)
          do (multiple-value-bind (wm a parent)
                 (placed-window-wm (list place) :focused-p t :area '(0 0 800 600))
               (declare (ignore a))
               (let ((cell (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
                     (new (opened-dialog wm :parent parent)))
                 (is (equal (list new cell)
                            (multiple-value-list (keyboard-focus (wm-seat wm) wm)))
                     "~S" place)
                 (is (equal (list parent new) (floats-bottom-up wm cell)) "~S" place))))))

(test a-floating-window-has-no-title-while-it-has-a-parent
  (with-dialogs ()
    (setf *style* (test-style :bar-height 20 :title-bars t))
    (let* ((wm (dialog-wm))
           (new (opened-dialog wm)))
      (flet ((titled ()
               (mapcar #'second (bar-forms (fresh-plan wm)))))
        (is (equal '(x y) (titled)))
        (setf (window-parent new) nil)
        (is (equal (list 'x 'y new) (titled)) "its parent closed")))))

(test a-dialog-stays-above-its-floating-parent-when-that-is-focused
  (with-dialogs ()
    (multiple-value-bind (wm a parent) (placed-window-wm '(:float) :focused-p t
                                                                  :area '(0 0 800 600))
      (declare (ignore a))
      (let ((new (opened-dialog wm :parent parent)))
        (take-focus (wm-seat wm) parent wm)
        (is (eq parent (primary-focus wm)))
        (is (equal (list parent new) (floats-bottom-up wm (presented-cell wm))))))))

(test a-minimised-dialog-does-not-take-the-focus
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (opened-dialog wm :minimised-p t)
      (is (= 1 (length (float-tiles wm))))
      (is (eq 'y (primary-focus wm))))))

(test a-dialog-shows-the-hidden-floats-it-joins
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (setf (tier-shown-p :floats wm) nil)
      (let ((new (opened-dialog wm)))
        (is-true (tier-shown-p :floats wm))
        (is (eq new (primary-focus wm)))))))

(test a-dialog-leaves-a-pending-split-for-the-next-window
  (with-dialogs ()
    (let ((wm (dialog-wm)))
      (set-hint (presented-cell wm) 'y :left)
      (opened-dialog wm)
      (is (equal '(y :left) (hint-data (cell-hint (presented-cell wm))))))))

(test the-setting-decides-which-new-windows-float
  (with-dialogs ((constantly nil))
    (let ((wm (dialog-wm)))
      (opened-dialog wm)
      (is (null (float-tiles wm)))))
  (with-dialogs ((constantly t))
    (let ((wm (dialog-wm)))
      (opened-dialog wm :parent nil)
      (is (equal '((200 150 400 300)) (float-tiles wm))))))

(test a-setting-that-fails-is-reported-and-the-window-is-tiled
  (with-dialogs ((lambda (window) (error "no answer for ~A" window)))
    (let ((wm (dialog-wm)))
      (multiple-value-bind (new sent) (opened-dialog wm)
        (is (= 1 (count :contained sent :key #'first)))
        (is (null (float-tiles wm)))
        (is (cell-holds-window-p (presented-cell wm) new))))))

(test windows-pasted-from-a-plain-float-float-one-by-the-last
  (with-gap-style (10)
    (let* ((p (identified-window 'p))
           (wm (float-tree-wm p (list p)))
           (n (identified-window 'n))
           (m (identified-window 'm)))
      (move-float wm (current-context wm) p '(1/8 1/4 1/4 1/4))
      (setf (orrery.wm::window-remembered-box m) (rect 0 0 1/8 1/8))
      (pasted-from wm n m)
      (is (equal `((,p) (,n) (,m)) (floats-form wm)))
      (is (equal '((100 150 200 150) (310 150 200 150) (520 150 100 75)) (float-tiles wm))
          "m by n, at the size it last floated at")
      (is (equal '(share-h () x y) (cell-form wm)))
      (is (eq n (primary-focus wm)) "the first has the focus"))))
