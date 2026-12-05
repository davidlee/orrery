;;;; Contexts: the WM's list of them, the sequence rules, and what a context
;;;; operation, reap and render do across several cells. Hand-built WMs, no
;;;; compositor. A test reads contexts through CURRENT-CONTEXT,
;;;; CONTEXT-SEQUENCE, FIND-CONTEXT, CONTEXT-CELLS and CONTEXT-BLANK-P, never
;;;; through a slot of one (STD-002). Expected values are written by hand.

(in-package #:orrery/tests)

(def-suite* contexts :in :unit)

(defun adopted-window (proxy node &optional (width 0) (height 0))
  "A window river announced and orrery has adopted, WIDTH by HEIGHT."
  (let ((window (sized-window proxy node width height)))
    (setf (orrery.wm::window-new-p window) nil)
    window))

(defun trailing-context (wm)
  "The last context of WM's sequence."
  (car (last (context-sequence wm))))

(defun cell-tree-form (cell)
  "The literal for CELL's tree."
  (tree-form (cell-tree cell)))

(defun placed-window-plan (&rest windows)
  "A plan that places each of WINDOWS at (0 0 10 10)."
  (make-plan :windows (mapcar (lambda (window)
                                (cons window (placement (rect 0 0 10 10))))
                              windows)))

(defun names-window-p (wm window)
  "True when a cell of WM holds WINDOW in its tree or its stored plan, or a
seat's history names it."
  (or (some (lambda (cell)
              (or (member window (tree-windows (cell-tree cell)))
                  (assoc window (plan-windows (cell-plan cell)))))
            (context-cells wm))
      (some (lambda (seat)
              (find window (seat-history seat) :key #'occurrence-window))
            (wm-seats wm))))

(defparameter *reap-requests*
  (cons (cons :chrome 'orrery.wm::destroy-window-chrome) *manage-requests*)
  "The manage requests, and a recorder for the chrome a reap destroys first.")

(defun reap-sent (wm &key results)
  "Every request one REAP-CLOSED-WINDOWS of WM sends, oldest first. RESULTS as
for REQUESTS-SENT."
  (requests-sent *reap-requests* (lambda () (orrery.wm::reap-closed-windows wm))
                 :results results))

;;; Construction and the fixture

(test a-new-wm-has-one-current-context-and-it-is-blank
  (dolist (wm (list (make-test-wm) (wm-with-minter (counting-minter))))
    (is (= 1 (length (context-sequence wm))))
    (is (eq (current-context wm) (first (context-sequence wm))))
    (is (context-blank-p (current-context wm)))))

(test the-fixture-builds-the-further-contexts-in-order
  (let* ((wm (make-test-wm :tree '(share-h () a b) :focus '(a)
                           :contexts '((:tree (share-v () c d) :focus (d) :name "web")
                                       (:name "mail"))))
         (sequence (context-sequence wm))
         (cells (context-cells wm))
         (seat (first (wm-seats wm))))
    (is (= 4 (length sequence)) "two given, one first, one trailing")
    (is (eq (current-context wm) (first sequence)))
    (is (eq (find-context wm "web") (second sequence)))
    (is (eq (find-context wm "mail") (third sequence)))
    (is (equal '(share-h () a b) (cell-tree-form (first cells))))
    (is (equal '(share-v () c d) (cell-tree-form (second cells))))
    (is (eq 'a (seat-focus seat (first cells))))
    (is (eq 'd (seat-focus seat (second cells))))))

;;; Switching

(test switching-away-and-back-restores-the-tree-and-focus
  (let* ((wm (make-test-wm :tree '(share-h () a b) :focus '(b a)
                           :contexts '((:tree (share-v () c d) :focus (d c)))))
         (home (current-context wm))
         (away (find-context wm 2)))
    (is (equal '(share-h () a b) (cell-form wm)))
    (is (eq 'a (primary-focus wm)))
    (switch-to-context wm away)
    (is (equal '(share-v () c d) (cell-form wm)))
    (is (eq 'c (primary-focus wm)))
    (focus-window (first (wm-seats wm)) (current-cell wm) 'd)
    (switch-to-context wm home)
    (is (equal '(share-h () a b) (cell-form wm)))
    (is (eq 'a (primary-focus wm)))
    (switch-to-context wm away)
    (is (equal '(share-v () c d) (cell-form wm)))
    (is (eq 'd (primary-focus wm)))))

(test a-blank-context-left-behind-is-collected-and-a-named-empty-one-is-kept
  (let* ((wm (make-test-wm :contexts '((:name "web"))))
         (blank (current-context wm))
         (web (find-context wm "web")))
    (is (= 3 (length (context-sequence wm))) "the blank one, web, the trailing one")
    (switch-to-context wm web)
    (is (= 2 (length (context-sequence wm))))
    (is (null (find-context wm blank)) "the blank context left behind survived")
    (switch-to-context wm (trailing-context wm))
    (is (= 2 (length (context-sequence wm))))
    (is (eq web (find-context wm "web")) "the named empty context was collected")))

(test an-operation-given-a-removed-context-signals-an-error
  (let* ((wm (make-test-wm :contexts '((:name "web"))))
         (collected (current-context wm))
         (removed (find-context wm "web")))
    (remove-context wm removed)
    (switch-to-context wm (trailing-context wm))
    (is (null (find-context wm collected)))
    (is (null (find-context wm removed)))
    (let ((sequence (context-sequence wm)))
      (is (= 1 (length sequence)))
      (dolist (stale (list removed collected))
        (signals error (switch-to-context wm stale))
        (signals error (name-context wm stale "again"))
        (signals error (remove-context wm stale))
        (is (equal sequence (context-sequence wm)))))))

;;; Names

(test a-taken-name-is-refused-with-a-warning-and-a-contexts-own-name-changes-nothing
  (let* ((wm (make-test-wm :contexts '((:name "web") (:name "mail"))))
         (web (find-context wm "web"))
         (mail (find-context wm "mail")))
    (is (= 1 (length (warnings-from (lambda () (name-context wm mail "web"))))))
    (is (eq web (find-context wm "web")))
    (is (eq mail (find-context wm "mail")))
    (is (null (warnings-from (lambda () (name-context wm web "web")))))
    (is (eq web (find-context wm "web")))
    ;; the empty string is no name: refused like a taken one
    (is (= 1 (length (warnings-from (lambda () (name-context wm mail ""))))))
    (is (eq mail (find-context wm "mail")))
    (is (null (warnings-from (lambda () (name-context wm mail "post")))))
    (is (eq mail (find-context wm "post")))
    (is (null (find-context wm "mail")))))

(test a-nil-name-removes-the-name-and-the-empty-context-is-collected-after-a-switch-away
  (let* ((wm (make-test-wm :contexts '((:name "web"))))
         (web (find-context wm "web")))
    (switch-to-context wm web)
    (name-context wm web nil)
    (is (null (find-context wm "web")))
    (is (= 2 (length (context-sequence wm))) "an unnamed current context was collected")
    (switch-to-context wm (trailing-context wm))
    (is (= 1 (length (context-sequence wm))))
    (is (null (find-context wm web)))))

;;; Removing

(test removing-a-context-orphans-the-windows-only-it-held-and-warns-with-their-number
  (let* ((wm (make-test-wm :tree '(share-h () a b) :focus '(a b)
                           :contexts '((:tree (share-h () b c d e) :focus (c d)))))
         (seat (first (wm-seats wm)))
         (doomed (find-context wm 2)))
    (setf (wm-windows wm) (list 'a 'b 'c 'd 'e))
    (let ((warnings (warnings-from (lambda () (remove-context wm doomed)))))
      (is (= 1 (length warnings)))
      (is (search "3 window" (first warnings)) "the warning does not give the count: ~S" warnings))
    (is (equal '(a b c d e) (wm-windows wm)) "a window was closed")
    (is (null (find-context wm doomed)))
    (is (equal '(share-h () a b) (cell-form wm)))
    (is (equal '(b a) (mapcar #'occurrence-window (seat-history seat))))))

(test removing-the-current-context-makes-the-next-one-current
  (let* ((wm (make-test-wm :tree '(share-h () a b)
                           :contexts '((:tree (share-v () c) :name "web"))))
         (home (current-context wm))
         (web (find-context wm "web")))
    (is (= 1 (length (warnings-from (lambda () (remove-context wm home))))))
    (is (eq web (current-context wm)))
    (is (equal '(share-v () c) (cell-form wm)))
    (is (null (find-context wm home)))))

(test removing-the-trailing-context-is-refused
  (let* ((wm (make-test-wm :contexts '((:name "web"))))
         (before (context-sequence wm)))
    (is (= 1 (length (warnings-from (lambda ()
                                      (remove-context wm (trailing-context wm)))))))
    (is (equal before (context-sequence wm)))))

;;; Reap

(test reap-removes-a-closed-window-from-every-cell-and-every-seats-history-and-destroys-its-proxies-last
  (let* ((closed (make-window :closed-window :closed-node))
         (staying (make-window :staying-window :staying-node))
         (other (make-window :other-window :other-node))
         (seats (list (make-seat :one) (make-seat :two)))
         (wm (make-test-wm :tree (list 'master-stack nil closed staying)
                           :seats seats
                           :contexts (list (list :tree (list 'master-stack nil closed other)))))
         (cells (context-cells wm)))
    (dolist (seat seats)
      (focus-in-order seat (first cells) (list staying closed))
      (focus-in-order seat (second cells) (list other closed)))
    (setf (window-closed-p closed) t
          (wm-windows wm) (list closed staying other))
    (let ((named-at-destroy :unset))
      (is (equal (list (list :chrome wm closed)
                       (list :destroy-node :closed-node)
                       (list :destroy-window :closed-window))
                 (reap-sent
                  wm
                  ;; at the first proxy request, does any cell or history name it?
                  :results (list (cons :destroy-node
                                       (lambda (&rest arguments)
                                         (declare (ignore arguments))
                                         (setf named-at-destroy (names-window-p wm closed))
                                         nil))))))
      (is (null named-at-destroy) "a cell or a history still named the window when its proxy went"))
    (is (equal (list 'master-stack nil staying) (cell-tree-form (first cells))))
    (is (equal (list 'master-stack nil other) (cell-tree-form (second cells))))
    (is (equal (list staying other) (wm-windows wm)))
    (dolist (seat seats)
      (is (notany (lambda (entry) (eq closed (occurrence-window entry))) (seat-history seat))
          "a seat's history still names the reaped window")
      (is (eq staying (seat-focus seat (first cells))))
      (is (eq other (seat-focus seat (second cells)))))))

(test after-a-manage-that-reaped-a-shared-window-no-cells-stored-plan-names-it
  (with-test-root ((test-keymap))
    (let* ((shared (adopted-window :shared :shared-node))
           (other (adopted-window :other :other-node))
           (wm (make-test-wm :tree (list 'master-stack nil shared)
                             :plan (placed-window-plan shared)
                             :contexts (list (list :tree (list 'master-stack nil shared other)
                                                   :plan (placed-window-plan shared other))))))
      (setf (window-closed-p shared) t
            (wm-windows wm) (list shared other))
      (manage-sent wm)
      (dolist (cell (context-cells wm))
        (is (null (assoc shared (plan-windows (cell-plan cell))))
            "a stored plan still names the reaped window")))))

(test a-context-emptied-by-reap-is-collected-in-the-same-manage
  (with-test-root ((test-keymap))
    (let* ((staying (adopted-window :staying :staying-node))
           (lonely (adopted-window :lonely :lonely-node))
           (wm (make-test-wm :tree (list 'master-stack nil staying)
                             :contexts (list (list :tree (list 'master-stack nil lonely)))))
           (emptied (find-context wm 2)))
      (setf (wm-windows wm) (list staying lonely))
      (is (= 3 (length (context-sequence wm))))
      (setf (window-closed-p lonely) t)
      (manage-sent wm)
      (is (= 2 (length (context-sequence wm))))
      (is (null (find-context wm emptied)))))
  ;; the current context emptied by reap is kept
  (with-test-root ((test-keymap))
    (let* ((solo (adopted-window :solo :solo-node))
           (wm (make-test-wm :tree (list 'master-stack nil solo)))
           (home (current-context wm)))
      (setf (wm-windows wm) (list solo)
            (window-closed-p solo) t)
      (manage-sent wm)
      (is (eq home (current-context wm)))
      (is (= 2 (length (context-sequence wm)))))))

;;; Focus

(test entering-an-empty-context-sends-clear-focus-once
  (with-test-root ((test-keymap))
    (let* ((a (adopted-window :a :a-node))
           (wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                             :contexts '((:name "web")))))
      (setf (wm-windows wm) (list a))
      (let ((first-sequence (kinds (manage-sent wm))))
        (is (member :focus first-sequence) "the seat never focused the window")
        (is (not (member :clear-focus first-sequence))))
      (switch-to-context wm (find-context wm "web"))
      (is (= 1 (count :clear-focus (kinds (manage-sent wm)))))
      (is (zerop (count :clear-focus (kinds (manage-sent wm))))
          "a later sequence sent again"))))

;;; Render

(test render-shows-the-shared-window-and-hides-the-outgoing-contexts-own
  (with-zero-style
    (let* ((shared (adopted-window :shared :shared-node 50 50))
           (outgoing-only (adopted-window :outgoing :outgoing-node 50 50))
           (incoming-only (adopted-window :incoming :incoming-node 50 50))
           (wm (make-test-wm :tree (list 'share-h nil shared outgoing-only)
                             :area '(0 0 100 50)
                             :contexts (list (list :tree (list 'share-h nil shared incoming-only))))))
      (setf (wm-windows wm) (list shared outgoing-only incoming-only))
      (flet ((arranged-and-rendered ()
               (requests-sent *render-requests* (lambda () (arrange wm) (render wm)))))
        (is (equal '((:propose-dimensions :shared 50 50) (:propose-dimensions :outgoing 50 50)
                     (:show :shared) (:set-position :shared-node 0 0)
                     (:show :outgoing) (:set-position :outgoing-node 50 0)
                     (:hide :incoming))
                   (arranged-and-rendered)))
        (switch-to-context wm (find-context wm 2))
        (is (equal '((:propose-dimensions :shared 50 50) (:propose-dimensions :incoming 50 50)
                     (:show :shared) (:set-position :shared-node 0 0)
                     (:show :incoming) (:set-position :incoming-node 50 0)
                     (:hide :outgoing))
                   (arranged-and-rendered)))))))

(test render-sends-nothing-for-a-window-river-announced-and-not-adopted
  (with-zero-style
    (let* ((shown (adopted-window :shown :shown-node 100 50))
           (announced (make-window :announced :announced-node))
           (wm (make-test-wm :tree (list 'share-h nil shown) :area '(0 0 100 50))))
      (setf (wm-windows wm) (list shown announced))
      (is (equal '((:propose-dimensions :shown 100 50)
                   (:show :shown) (:set-position :shown-node 0 0))
                 (requests-sent *render-requests* (lambda () (arrange wm) (render wm))))))))

(test a-window-marked-closed-and-still-in-the-plan-gets-its-plan-requests-and-no-extra-hide
  (with-zero-style
    (let* ((a (adopted-window :a :a-node 50 50))
           (b (adopted-window :b :b-node 50 50))
           (gone (adopted-window :gone :gone-node 50 50))
           (wm (make-test-wm :tree (list 'share-h nil a b) :area '(0 0 100 50))))
      (setf (wm-windows wm) (list a b gone))
      (requests-sent *render-requests* (lambda () (arrange wm)))
      (setf (window-closed-p b) t
            (window-closed-p gone) t)
      (is (equal '((:show :a) (:set-position :a-node 0 0)
                   (:show :b) (:set-position :b-node 50 0))
                 (requests-sent *render-requests* (lambda () (render wm))))))))

;;; The selection

(test a-selection-is-void-after-a-switch-away-and-back
  (let* ((wm (outline-wm :contexts '((:tree (share-h () x y) :focus (y)))))
         (home (current-context wm)))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (equal '(:top :bottom :left :right) (outline-edges wm)))
    (switch-to-context wm (find-context wm 2))
    (switch-to-context wm home)
    (is (null (outline-edges wm)))))

(test a-selection-is-void-after-a-window-closes-in-a-hidden-context
  (let* ((x (adopted-window :x :x-node))
         (y (adopted-window :y :y-node))
         (wm (outline-wm :contexts (list (list :tree (list 'share-h nil x y) :focus (list x))))))
    (setf (wm-windows wm) (list x y))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (equal '(:top :bottom :left :right) (outline-edges wm)))
    (setf (window-closed-p x) t)
    (reap-sent wm)
    (is (not (names-window-p wm x)))
    (is (null (outline-edges wm)) "the selection survived a write to the seat's history")))
