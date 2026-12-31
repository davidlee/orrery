;;;; Contexts: the WM's list of them, the sequence rules, and what a context
;;;; operation, reap and render do across several cells. Hand-built WMs, no
;;;; compositor. A test reads contexts through CURRENT-CONTEXT,
;;;; CONTEXT-SEQUENCE, FIND-CONTEXT, WM-CELLS and CONTEXT-BLANK-P, never
;;;; through a slot of one (STD-002). Expected values are written by hand.

(in-package #:orrery/tests)

(def-suite* contexts :in :unit)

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
            (wm-cells wm))
      (some (lambda (seat)
              (find window (seat-history seat) :key #'occurrence-window))
            (wm-seats wm))))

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
         (cells (wm-cells wm))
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
    (setf (seat-focus (first (wm-seats wm)) (presented-cell wm)) 'd)
    (switch-to-context wm home)
    (is (equal '(share-h () a b) (cell-form wm)))
    (is (eq 'a (primary-focus wm)))
    (switch-to-context wm away)
    (is (equal '(share-v () c d) (cell-form wm)))
    (is (eq 'd (primary-focus wm)))))

(test the-first-context-and-a-new-one-take-the-default-rule
  ;; *RULES* is the cycle only: it chooses no root, whatever it holds
  (let ((*rules* '(share-v)))
    (dolist (rule '(share-h run-h))
      (let* ((*default-rule* rule)
             (wm (make-test-wm)))
        (add-context wm)
        (is (equal (list rule rule)
                   (mapcar (lambda (context)
                             (container-rule (cell-tree (cell-of wm context))))
                           (context-sequence wm)))
            "with ~S as the default" rule)))))

(test cell-of-answers-the-cell-of-a-context-on-a-display
  (let* ((wm (make-test-wm :contexts '((:name "web"))))
         (current (current-context wm))
         (web (find-context wm "web"))
         (cell (second (wm-cells wm))))
    (is (eq (presented-cell wm) (cell-of wm)) "the current one by default")
    (is (eq cell (cell-of wm web)) "a context")
    (is (eq cell (cell-of wm "web")) "a name")
    (is (eq cell (cell-of wm 2)) "a position")
    (remove-context wm web)
    (is (eq cell (cell-of wm web)) "a removed context")
    (signals error (cell-of wm current "DP-1"))
    (set-up-monitor wm "DP-1" :monitor (focused-monitor wm))
    (is (eq (presented-cell wm) (cell-of wm current "DP-1")) "its connector")
    (signals error (cell-of wm current "DP-2"))))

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
         (cells (wm-cells wm)))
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
      (dolist (cell (wm-cells wm))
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
      (setf (wm-windows wm) (list shared outgoing-only incoming-only)
            (window-proposed-p incoming-only) t)     ; as when it arrived
      (flet ((arranged-and-rendered ()
               (requests-sent *render-requests* (lambda () (arrange wm) (render wm)))))
        (is (equal '((:propose-dimensions :shared 50 50) (:propose-dimensions :outgoing 50 50)
                     (:show :shared) (:set-position :shared-node 0 0)
                     (:show :outgoing) (:set-position :outgoing-node 50 0)
                     (:hide :incoming))
                   (without-clip-requests (arranged-and-rendered))))
        (switch-to-context wm (find-context wm 2))
        (is (equal '((:propose-dimensions :shared 50 50) (:propose-dimensions :incoming 50 50)
                     (:show :shared) (:set-position :shared-node 0 0)
                     (:show :incoming) (:set-position :incoming-node 50 0)
                     (:hide :outgoing))
                   (without-clip-requests (arranged-and-rendered))))))))

(test a-context-switch-leaves-the-rendered-cell-until-render-draws-the-new-one
  (let* ((wm (make-test-wm :tree '(share-h () a)
                           :contexts (list (list :tree '(share-h () b)))))
         (first-cell (presented-cell wm)))
    (render wm)
    (is (equal (list first-cell :tiled (focused-monitor wm) 'a)
               (first (wm-rendered-layers wm))))
    (switch-to-context wm (find-context wm 2))
    (is (not (assoc (presented-cell wm) (wm-rendered-layers wm)))
        "the new current cell has not been drawn")
    (render wm)
    (is (assoc (presented-cell wm) (wm-rendered-layers wm)))))

(test render-sends-nothing-for-a-window-river-announced-and-not-adopted
  (with-zero-style
    (let* ((shown (adopted-window :shown :shown-node 100 50))
           (announced (make-window :announced :announced-node))
           (wm (make-test-wm :tree (list 'share-h nil shown) :area '(0 0 100 50))))
      (setf (wm-windows wm) (list shown announced))
      (is (equal '((:propose-dimensions :shown 100 50)
                   (:show :shown) (:set-position :shown-node 0 0))
                 (without-clip-requests
                  (requests-sent *render-requests* (lambda () (arrange wm) (render wm)))))))))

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
                 (without-clip-requests
                  (requests-sent *render-requests* (lambda () (render wm)))))))))

;;; The selection

(test a-selection-is-void-after-a-switch-away-and-back
  (let* ((wm (outline-wm :contexts '((:tree (share-h () x y) :focus (y)))))
         (home (current-context wm)))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (equal '((0 :top) (0 :bottom) (0 :left) (0 :right)) (outline-strips wm)))
    (switch-to-context wm (find-context wm 2))
    (switch-to-context wm home)
    (is (null (outline-strips wm)))))

(test a-selection-is-void-after-a-window-closes-in-a-hidden-context
  (let* ((x (adopted-window :x :x-node))
         (y (adopted-window :y :y-node))
         (wm (outline-wm :contexts (list (list :tree (list 'share-h nil x y) :focus (list x))))))
    (setf (wm-windows wm) (list x y))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (equal '((0 :top) (0 :bottom) (0 :left) (0 :right)) (outline-strips wm)))
    (setf (window-closed-p x) t)
    (reap-sent wm)
    (is (not (names-window-p wm x)))
    (is (null (outline-strips wm)) "the selection survived a write to the seat's history")))

(test an-edit-that-makes-a-container-keeps-the-selection
  "RSK-011: EDIT-TREE stamps what the edit returns, and stamping a tree that
gained a container hands the cell a copy. The kept selection (DEC-073) is made
against the stored tree, so the copy does not void it."
  (let* ((wm (outline-wm))
         (seat (first (wm-seats wm)))
         (root (function (lambda (selected)
                           ;; a function that makes a container returns a new one,
                           ;; as a group or a wrap does, so the cell stamps a copy
                           (container (container-rule selected)
                                      :params (list (rule-params-key
                                                     (container-rule selected))
                                                    '(:marker t))
                                      :children (container-children selected))))))
    (run-command-as wm seat #'select-parent)
    (run-command-as wm seat #'select-parent)
    (is-true (selected-container wm) "fixture: nothing is selected")
    (run-command-as wm seat #'orrery.commands::edit-selected-container root)
    (let ((after (selected-container wm)))
      (is-true after "the selection was lost when the edit made a container")
      (is (eq (car (last (lineage (cell-tree (presented-cell wm)) 'c))) after)
          "the selection moved off the root"))))

;;; Memberships

(test attachable-p-wants-an-adopted-open-window-in-the-wms-list
  (destructuring-bind (ok stranger closed) (adopted-windows :ok :stranger :closed)
    (let ((announced (make-window :announced :announced-node))
          (wm (make-test-wm)))
      (register-windows wm ok announced closed)
      (setf (window-closed-p closed) t)
      (is (attachable-p wm ok))
      (is (not (attachable-p wm stranger)) "a window not in the WM's list")
      (is (not (attachable-p wm announced)) "a window river announced, not adopted")
      (is (not (attachable-p wm closed)) "a window river closed"))))

(test orphans-are-the-attachable-windows-in-no-context
  (destructuring-bind (held shared lonely closed stranger)
      (adopted-windows :held :shared :lonely :closed :stranger)
    (let* ((announced (make-window :announced :announced-node))
           (wm (make-test-wm :tree (list 'share-h nil held shared)
                             :contexts (list (list :tree (list 'share-h nil shared))))))
      (register-windows wm held shared lonely announced closed)
      (setf (window-closed-p closed) t)
      (is (equal (list lonely) (orphans wm)))
      (is (equal (list (current-context wm) (find-context wm 2))
                 (window-contexts wm shared)))
      (is (null (window-contexts wm lonely)))
      (is (null (window-contexts wm stranger))))))

(test an-attach-to-another-context-uses-that-cells-focus-and-hint-and-leaves-its-focus
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a)
                             :focus (list a)
                             :contexts (list (list :tree '(share-h () x y) :focus '(x y)))))
           (seat (current-seat wm))
           (other (find-context wm 2))
           (cell (second (wm-cells wm)))
           (*new-window-policy* :after-focused))
      (register-windows wm a w)
      (set-hint cell 'y :bottom)
      (is (attach-to-context wm seat (list w) other))
      ;; the hint on y is honoured because y, not a, is the focus of that cell
      (is (equal (list 'share-h nil 'x (list 'share-v nil 'y w)) (cell-tree-form cell)))
      (is (eq 'y (seat-focus seat cell)) "the focus there changed")
      (is (equal (list 'y 'x w) (seat-focus-history seat cell))
          "the window is not the least recent entry there")
      (is (null (cell-hint cell)) "the hint was not taken")
      (is (equal (list 'share-h nil a) (cell-form wm)) "the current cell changed"))))

(test a-window-attached-to-another-context-has-a-width-of-its-own-there
  (let* ((a (first (adopted-windows :a)))
         (wm (make-test-wm :tree `(share-h () (,a 2 1/3))
                           :focus (list a)
                           :contexts '((:tree (share-h () (x 1 1/4)) :focus (x)))))
         (cell (second (wm-cells wm)))
         (*new-window-policy* :last))
    (register-windows wm a)
    (is (attach-to-context wm (current-seat wm) (list a) (find-context wm 2)))
    (is (equal `(share-h () (x 1 1/4) ,a) (cell-tree-form cell))
        "the new occurrence did not enter with no width")
    (edit-tree cell (lambda (tree) (tree-with-width tree a 2/3)))
    (is (equal `(share-h () (x 1 1/4) (,a 1 2/3)) (cell-tree-form cell)))
    (is (equal `(share-h () (,a 2 1/3)) (cell-form wm))
        "the width there reached the current context")))

(test an-attach-of-a-window-not-attachable-warns-and-changes-nothing
  (destructuring-bind (a gone) (adopted-windows :a :gone)
    (let* ((announced (make-window :announced :announced-node))
           (wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)))
           (home (current-context wm)))
      (register-windows wm a gone announced)
      (setf (window-closed-p gone) t)
      (let ((before (membership-state wm)))
        (dolist (window (list gone announced))
          (let (result)
            (is (= 1 (length (warnings-from
                              (lambda ()
                                (setf result (attach-to-context wm (current-seat wm)
                                                                (list window) home)))))))
            (is (null result))))
        (is (equal before (membership-state wm)))))))

(test an-attach-honours-the-contexts-own-policy
  (destructuring-bind (w) (adopted-windows :w)
    (let* ((wm (make-test-wm :contexts '((:tree (share-h () x y) :focus (x)))))
           (other (find-context wm 2))
           (*new-window-policy* :last))
      (register-windows wm w)
      (setf (context-new-window-policy other) :first)
      (attach-to-context wm (current-seat wm) (list w) other)
      (is (equal (list 'share-h nil w 'x 'y) (cell-tree-form (second (wm-cells wm))))
          "the default policy won over the context's own"))))

(test an-attach-of-a-window-already-present-changes-nothing-and-keeps-the-hint
  (destructuring-bind (w) (adopted-windows :w)
    (let* ((wm (make-test-wm :contexts (list (list :tree (list 'share-h nil 'x w)
                                                   :focus (list 'x)))))
           (other (find-context wm 2)))
      (register-windows wm w)
      (set-hint (second (wm-cells wm)) 'x :bottom)
      (let ((before (membership-state wm)))
        (is (null (attach-to-context wm (current-seat wm) (list w) other)))
        (is (equal before (membership-state wm)))
        (is (equal '(x :bottom) (hint-data (cell-hint (second (wm-cells wm))))))))))

(test an-attach-to-the-current-context-focuses-the-window
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil w)))))
          (*new-window-policy* :after-focused))
      (register-windows wm a w)
      (is (attach-to-context wm (current-seat wm) (list w) (current-context wm)))
      (is (equal (list 'share-h nil a w) (cell-form wm)))
      (is (eq w (primary-focus wm)))
      (is (context-blank-p (trailing-context wm)))
      (is (= 3 (length (context-sequence wm)))))))

(test a-detach-moves-the-focus-to-the-next-window-in-that-cell
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a b)
                            :contexts (list (list :tree (list 'share-h nil b)
                                                  :focus (list b))))))
      (register-windows wm a b)
      (is (eq b (primary-focus wm)))
      (is (null (warnings-from (lambda () (detach-from-context wm (list b) (current-context wm))))))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (eq a (primary-focus wm)))
      (is (eq b (seat-focus (current-seat wm) (second (wm-cells wm))))
          "the detach forgot the window's occurrence in the other context")
      (is (null (orphans wm)) "the other context still holds it"))))

(test a-detach-from-a-windows-only-context-warns-and-orphans-it
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a b))))
      (register-windows wm a b)
      (is (= 1 (length (warnings-from
                        (lambda () (detach-from-context wm (list b) (current-context wm)))))))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (eq a (primary-focus wm)))
      (is (equal (list b) (orphans wm))))))

(test a-detach-of-a-window-not-in-the-cell-or-not-attachable-changes-nothing
  (destructuring-bind (a w gone) (adopted-windows :a :w :gone)
    (let* ((announced (make-window :announced :announced-node))
           (wm (make-test-wm :tree (list 'share-h nil a gone announced) :focus (list a)
                             :contexts (list (list :tree (list 'share-h nil w)))))
           (home (current-context wm)))
      (register-windows wm a w gone announced)
      (setf (window-closed-p gone) t)
      (let ((before (membership-state wm)))
        (is (null (warnings-from (lambda () (detach-from-context wm (list w) home))))
            "a window not in the cell")
        (is (= 1 (length (warnings-from (lambda () (detach-from-context wm (list gone) home)))))
            "a closed window")
        (is (= 1 (length (warnings-from
                          (lambda () (detach-from-context wm (list announced) home)))))
            "an announced window")
        (is (equal before (membership-state wm)))))))

;;; What a move reports: :moved, :detached or :unchanged, and nil for a refusal
;;; (IMP-122, DEC-269).

(test a-move-to-a-destination-that-holds-the-window-detaches-it-from-the-source-only
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let ((wm (make-test-wm :tree (list 'share-h nil a w) :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil w 'x))))))
      (register-windows wm a w)
      (multiple-value-bind (warnings outcome)
          (warnings-from (lambda ()
                           (move-window-to-cell wm (current-seat wm) w
                                                   (cell-of wm (find-context wm 2)) (cell-of wm))))
        (is (null warnings))
        (is (eq :detached outcome) "it says it detached rather than moved"))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (equal (list 'share-h nil w 'x) (cell-tree-form (second (wm-cells wm))))))))

(test a-move-puts-the-window-in-the-destination-only-and-reports-moved
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let ((wm (make-test-wm :tree (list 'share-h nil a w) :focus (list a w)
                            :contexts '((:tree (share-h () x) :focus (x)))))
          (*new-window-policy* :last))
      (register-windows wm a w)
      (multiple-value-bind (warnings outcome)
          (warnings-from (lambda ()
                           (move-window-to-cell wm (current-seat wm) w
                                                   (cell-of wm (find-context wm 2)) (cell-of wm))))
        (is (null warnings))
        (is (eq :moved outcome)))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (eq a (primary-focus wm)))
      (is (equal (list 'share-h nil 'x w) (cell-tree-form (second (wm-cells wm)))))
      (is (equal (list (find-context wm 2)) (window-contexts wm w))))))

(test a-move-of-a-float-reports-moved
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :floating (floats-in-box f)
                             :contexts '((:tree (share-h () x) :focus (x)))))
           (destination (find-context wm 2)))
      (register-windows wm a f)
      (multiple-value-bind (warnings outcome)
          (warnings-from (lambda ()
                           (move-window-to-cell wm (current-seat wm) f (cell-of wm destination)
                                                   (cell-of wm))))
        (is (null warnings))
        (is (eq :moved outcome)))
      (is (equal (list f) (mapcar #'car (floating-form (cell-of wm destination))))
          "it arrived floating, so the float path reports too"))))

(test a-move-to-the-same-context-reports-unchanged-and-refuses-nothing
  ;; GONE is closed, so this also pins the precedence: the same context answers
  ;; before any check runs, and nothing is refused.
  (destructuring-bind (a gone) (adopted-windows :a :gone)
    (let ((wm (make-test-wm :tree (list 'share-h nil a gone) :focus (list a))))
      (register-windows wm a gone)
      (setf (window-closed-p gone) t)
      (let ((before (membership-state wm)))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda ()
                             (move-window-to-cell wm (current-seat wm) gone
                                                     (cell-of wm)
                                                     (cell-of wm))))
          (is (null warnings) "the same context is not a refusal")
          (is (eq :unchanged outcome) "it says that nothing happened"))
        (is (equal before (membership-state wm)))))))

(test a-move-with-a-failed-check-changes-nothing
  (destructuring-bind (a w gone) (adopted-windows :a :w :gone)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a gone) :focus (list a)
                             :contexts (list (list :tree (list 'share-h nil w)))))
           (seat (current-seat wm))
           (home (current-context wm))
           (other (find-context wm 2)))
      (register-windows wm a w gone)
      (setf (window-closed-p gone) t)
      (let ((before (membership-state wm)))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (move-window-to-cell wm seat w
                                                           (cell-of wm other) (cell-of wm home))))
          (is (= 1 (length warnings)) "a window not in the source")
          (is (null outcome) "a refusal answers nil"))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (move-window-to-cell wm seat gone
                                                           (cell-of wm other) (cell-of wm home))))
          (is (= 1 (length warnings)) "a window not attachable")
          (is (null outcome) "a refusal answers nil"))
        (is (equal before (membership-state wm)))))))

(test a-move-of-a-tile-whose-arrival-signals-leaves-the-window-in-the-source-only
  (destructuring-bind (w) (adopted-windows :w)
    (let* ((wm (make-test-wm :tree (list 'share-h nil w)
                             :contexts '((:tree (share-h () x) :focus (x)))))
           (seat (current-seat wm))
           (destination (find-context wm 2))
           (cell (second (wm-cells wm))))
      (register-windows wm w)
      (setf (context-new-window-policy destination) :bogus)
      (signals error (move-window-to-cell wm seat w (cell-of wm destination) (cell-of wm)))
      (is (equal (list 'share-h nil w) (cell-form wm)))
      (is (equal '(share-h () x) (cell-tree-form cell)))
      (is (not (member w (seat-focus-history seat cell)))))))

(test an-attach-to-a-context-that-is-not-current-voids-the-selection
  (destructuring-bind (x y w) (adopted-windows :x :y :w)
    (let ((wm (outline-wm :contexts (list (list :tree (list 'share-h nil x y)
                                                :focus (list x))))))
      (register-windows wm x y w)
      (run-command-as wm (current-seat wm) #'select-parent)
      (is (equal '((0 :top) (0 :bottom) (0 :left) (0 :right)) (outline-strips wm)))
      (attach-to-context wm (current-seat wm) (list w) (find-context wm 2))
      (is (null (outline-strips wm)) "the selection survived a write to the seat's history"))))

(test an-attach-by-a-second-seat-focuses-it-there-and-leaves-the-containers-active-child
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((primary (make-seat :primary))
             (other-seat (make-seat :second))
             (wm (make-test-wm :tree (list 'overlay nil a) :seats (list primary other-seat)
                               :focus (list a) :area '(0 0 100 50)
                               :contexts (list (list :tree (list 'share-h nil b)))))
             (cell (presented-cell wm)))
        (register-windows wm a b)
        (setf (seat-focus other-seat cell) a)
        (is (attach-to-context wm other-seat (list b) (current-context wm)))
        (is (eq b (seat-focus other-seat cell)))
        (is (eq a (primary-focus wm)))
        (is (fresh-visible-p wm a) "the container stopped showing a")
        (is (not (fresh-visible-p wm b)) "the container shows b")))))

(defun manage-and-resize (wm windows)
  "Manage WM, and give each of WINDOWS the size proposed for it, as its client
would report. Return the proposals and focus requests the manage sent, in order."
  (let ((sent (remove-if-not (lambda (request)
                               (member (first request) '(:propose-dimensions :focus)))
                             (manage-sent wm))))
    (loop for (kind proxy width height) in sent
          for window = (and (eq kind :propose-dimensions)
                            (find proxy windows :key #'window-proxy))
          when window
            do (setf (window-width window) width
                     (window-height window) height))
    sent))

(test a-to-b-to-a-with-a-shared-window-puts-each-cells-arrangement-on-screen
  ;; Area 100 by 50, zero style; the shared window is in both contexts.
  ;; A: (share-h shared a-only), a-only focused: shared 0 0 50 50, a-only 50 0 50 50.
  ;; B: (share-v b-only shared), shared focused: b-only 0 0 100 25, shared 0 25 100 25.
  ;; The shared window's own size follows each proposal, as a client's would.
  (with-zero-style
    (with-test-root ((test-keymap))
      (destructuring-bind (shared a-only b-only) (adopted-windows :shared :a-only :b-only)
        (let* ((windows (list shared a-only b-only))
               (wm (make-test-wm :tree (list 'share-h nil shared a-only)
                                 :focus (list shared a-only)
                                 :area '(0 0 100 50)
                                 :contexts (list (list :tree (list 'share-v nil b-only shared)
                                                       :focus (list b-only shared))))))
          (apply #'register-windows wm windows)
          (setf (window-proposed-p b-only) t)     ; as when it arrived
          (is (equal '((:propose-dimensions :shared 50 50)
                       (:propose-dimensions :a-only 50 50)
                       (:focus :seat :a-only))
                     (manage-and-resize wm windows)))
          (is (equal '((:show :shared) (:set-position :shared-node 0 0)
                       (:show :a-only) (:set-position :a-only-node 50 0)
                       (:hide :b-only) (:place-top :a-only-node))
                     (without-clip-requests (rendered wm))))
          (switch-to-context wm (find-context wm 2))
          (is (equal '((:propose-dimensions :b-only 100 25)
                       (:propose-dimensions :shared 100 25)
                       (:focus :seat :shared))
                     (manage-and-resize wm windows)))
          (is (equal '((:show :b-only) (:set-position :b-only-node 0 0)
                       (:show :shared) (:set-position :shared-node 0 25)
                       (:hide :a-only) (:place-top :shared-node))
                     (without-clip-requests (rendered wm))))
          (switch-to-context wm (find-context wm 1))
          (is (equal '((:propose-dimensions :shared 50 50)
                       (:propose-dimensions :a-only 50 50)
                       (:focus :seat :a-only))
                     (manage-and-resize wm windows)))
          (is (equal '((:show :shared) (:set-position :shared-node 0 0)
                       (:show :a-only) (:set-position :a-only-node 50 0)
                       (:hide :b-only) (:place-top :a-only-node))
                     (without-clip-requests (rendered wm)))))))))

;;; The resolver (SL-025, DEC-245): which presented cell holds a window. The
;;; presented cell is the cell of the current context; a window it holds is a
;;; leaf of its tree or an entry of its floating list, and a window it does not
;;; hold answers nil. Every test states an answer, none a shape.

(test showing-cell-of-a-tiled-window-of-the-presented-context-is-the-presented-cell
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a w))))
      (is (eq (presented-cell wm) (showing-cell w wm)))
      (let ((*wm* wm))
        (is (eq (presented-cell wm) (showing-cell w))
            "the defaulted WM, which is the arity every command uses")))))

(test showing-cell-of-a-floating-window-of-the-presented-context-is-the-presented-cell
  ;; The floating list counts as membership, as it does for every membership test.
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (floatable-wm (list a) :floating (list (list w '(0 0 1/3 1/3))))))
      (is (member w (cell-windows (presented-cell wm))) "the window floats")
      (is (eq (presented-cell wm) (showing-cell w wm))))))

(test showing-cell-of-a-window-only-an-unpresented-context-holds-is-nil
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a) (list :windows (list b) :name "b"))))
      (is (equal (list (find-context wm "b")) (window-contexts wm b))
          "b is held, and only by a context that is not presented")
      (is (null (showing-cell b wm))))))

(test showing-cell-of-a-window-both-contexts-hold-is-the-presented-cell
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a w) (list :windows (list w) :name "b"))))
      (is (= 2 (length (window-contexts wm w))) "one window, two contexts")
      (is (eq (presented-cell wm) (showing-cell w wm))))))

(test showing-cell-of-nil-is-nil
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (contexts-wm (list a))))
      (is (null (showing-cell nil wm))))))

(test the-two-names-disagree-where-no-presented-cell-holds-the-window
  ;; The contrast the resolver exists for: PRESENTED-CELL answers in every state,
  ;; SHOWING-CELL answers only for a member. A command relies on both — it reads
  ;; the cell whether or not the resolver answers, and stops when it does not.
  (destructuring-bind (a b w) (adopted-windows :a :b :w)
    (dolist (wm (list (contexts-wm (list a) (list :windows (list b) :name "b"))
                      (contexts-wm (list a w))))
      (is (null (showing-cell b wm)) "no presented cell holds b")
      (is (cell-holds-window-p (presented-cell wm) a)
          "the presented cell still answers, and still holds its own window"))))

(test showing-cell-ignores-a-cells-stored-plan
  ;; The stored plan lags a drain and records no cell, so a window it still
  ;; places but the tree no longer holds is not a member. The docstring's second
  ;; prohibition has this as its only test.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a)
                             :plan (placed-window-plan a b))))
      (is (assoc b (plan-windows (cell-plan (presented-cell wm))))
          "fixture: the stored plan still places b")
      (is (null (showing-cell b wm)) "the plan is not consulted")
      (is (eq (presented-cell wm) (showing-cell a wm)) "the tree's window resolves"))))

(test showing-cell-of-a-window-only-an-unpresented-contexts-floating-list-holds-is-nil
  ;; Membership is a tree leaf OR a floating entry, so the other context's float
  ;; counts there and not here: a search over cells cannot stand in for the
  ;; resolver, and neither can a search over floating lists.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-test-wm
                :tree (list 'share-h nil a)
                :contexts (list (list :name "b"
                                      :floating (list (list b '(0 0 1/3 1/3))))))))
      (is (equal (list (find-context wm "b")) (window-contexts wm b))
          "b is held, and only by an unpresented context, as a float")
      (is (null (showing-cell b wm))))))

;;; Adoption through the placement

(test a-failed-adoption-is-retried-and-adopts-the-window-into-the-current-context-once
  (with-test-root ((test-keymap))
    (destructuring-bind (a) (adopted-windows :a)
      (let* ((fresh (make-window :fresh :fresh-node))
             (wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)))
             (context (current-context wm))
             (failed (progn (register-windows wm a fresh)
                            ;; a policy no placement supports
                            (setf (context-new-window-policy context) :bogus)
                            (manage-sent wm))))
        (is (eq :error (first (car (last failed)))) "adoption did not signal")
        (is (orrery.wm::window-new-p fresh))
        (is (null (window-contexts wm fresh)))
        (is (null (intersection '(:set-tiled :use-ssd) (kinds failed))))
        (setf (context-new-window-policy context) nil)
        (let ((retried (kinds (manage-sent wm))))
          (is (= 1 (count :set-tiled retried)))
          (is (= 1 (count :use-ssd retried))))
        (is (not (orrery.wm::window-new-p fresh)))
        (is (equal (list context) (window-contexts wm fresh)))
        (is (eq fresh (primary-focus wm)))
        (is (null (intersection '(:set-tiled :use-ssd) (kinds (manage-sent wm)))))))))

(test adoption-skips-placement-for-a-window-already-in-a-cell
  (with-test-root ((test-keymap))
    (destructuring-bind (a) (adopted-windows :a)
      (let* ((placed (make-window :placed :placed-node))
             (wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                               :contexts (list (list :tree (list 'share-h nil placed)))))
             (other (find-context wm 2)))
        (register-windows wm a placed)
        (let ((sent (kinds (manage-sent wm))))
          (is (= 1 (count :set-tiled sent)))
          (is (= 1 (count :use-ssd sent))))
        (is (not (orrery.wm::window-new-p placed)))
        (is (equal (list other) (window-contexts wm placed)))
        (is (eq a (primary-focus wm)) "adoption moved the focus")))))

(test adoption-lands-a-new-window-in-the-current-context-only
  (with-test-root ((test-keymap))
    (let* ((fresh (make-window :fresh :fresh-node))
           (wm (make-test-wm :contexts '((:name "web"))))
           (web (find-context wm "web")))
      (register-windows wm fresh)
      (switch-to-context wm web)
      (manage-sent wm)
      (is (equal (list web) (window-contexts wm fresh)))
      (is (eq fresh (primary-focus wm))))))

;;; Commands: the context functions and commands of no arguments. A command
;;; runs through RUN-COMMAND (it reads *WM*); the mailbox cases post it and
;;; manage. Keys are not under test: a test binds none and reads no default.

;;; Switching and naming

(test switch-context-with-an-unknown-name-names-the-trailing-context-and-adds-a-new-one
  (destructuring-bind (a) (adopted-windows :a)
    (let ((wm (contexts-wm (list a))))
      (is (null (command-warnings wm #'switch-context "web")))
      (let ((web (find-context wm "web")))
        (is (not (null web)))
        (is (eq web (current-context wm)))
        (is (= 3 (length (context-sequence wm))))
        (is (eq web (second (context-sequence wm))))
        (is (context-blank-p (trailing-context wm)))
        (is (not (eq web (trailing-context wm))))))))

;;; A new name to the move commands makes a context, as switch-context does
;;; (IMP-208).

(test move-to-context-with-an-unknown-name-moves-into-a-new-context-and-the-user-stays
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a b)))
           (home (current-context wm))
           (*new-window-policy* :last))
      (is (null (command-warnings wm #'move-to-context "web")))
      (let ((web (find-context wm "web")))
        (is (not (null web)) "no context took the new name")
        (is (equal (list web) (window-contexts wm a)) "the focused window did not move there")
        (is (eq home (current-context wm)) "the user followed the window")
        (is (context-blank-p (trailing-context wm)) "no blank context trails the sequence")))))

(test carry-to-context-moves-the-focused-window-and-the-user-follows-it
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (let* ((wm (contexts-wm (list a b) (list :windows (list c) :name "web")))
           (web (find-context wm "web"))
           (*new-window-policy* :last))
      (is (null (command-warnings wm #'carry-to-context "web")))
      (is (equal (list web) (window-contexts wm a)) "the window did not move to web alone")
      (is (eq web (current-context wm)) "the user did not follow the window")
      (is (eq a (primary-focus wm)) "the keyboard is not on the window carried"))))

(test carry-to-context-with-an-unknown-name-carries-into-a-new-context
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((wm (contexts-wm (list a b)))
          (*new-window-policy* :last))
      (is (null (command-warnings wm #'carry-to-context "web")))
      (let ((web (find-context wm "web")))
        (is (not (null web)) "no context took the new name")
        (is (equal (list web) (window-contexts wm a)) "the window did not move there")
        (is (eq web (current-context wm)) "the user did not follow the window")))))

(test two-switch-context-calls-with-new-names-in-one-mailbox-batch-make-two-contexts
  (with-test-root ((test-keymap))
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (contexts-wm (list a))))
        (manage-after-posting wm
                              (lambda () (switch-context "x"))
                              (lambda () (switch-context "y")))
        (let ((x (find-context wm "x"))
              (y (find-context wm "y")))
          (is (and x y (not (eq x y))) "the two names share a context")
          (is (eq y (current-context wm)))
          (is (= 4 (length (context-sequence wm))))
          (is (context-blank-p (trailing-context wm))))))))

(test the-designators-resolve-through-find-context-and-an-unresolvable-one-warns-and-changes-nothing
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (contexts-wm (list a) '(:name "b")))
           (home (current-context wm))
           (second (find-context wm 2)))
      (is (null (command-warnings wm #'rename-context "work")))
      (is (eq home (find-context wm "work")) "rename without a context names the current one")
      (is (null (command-warnings wm #'rename-context "second" 2)))
      (is (eq second (find-context wm "second")))
      (is (null (command-warnings wm #'switch-context 2)))
      (is (eq second (current-context wm)) "a position designates a context")
      (is (null (command-warnings wm #'switch-context "work")))
      (is (eq home (current-context wm)))
      (let ((before (context-sequence wm)))
        (is (= 1 (length (command-warnings wm #'switch-context 99))))
        (is (= 1 (length (command-warnings wm #'switch-context :nope))))
        (is (= 1 (length (command-warnings wm #'close-context 99))))
        (is (= 1 (length (command-warnings wm #'rename-context "x" 99))))
        (is (equal before (context-sequence wm)))
        (is (eq home (current-context wm))))
      (is (null (command-warnings wm #'close-context "second")))
      (is (null (find-context wm "second")))
      (is (= 2 (length (context-sequence wm)))))))

;;; last-context

(test last-context-returns-to-the-previous-context-and-back
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a) (list :windows (list b) :name "b")))
           (home (current-context wm))
           (other (find-context wm "b")))
      (run-command wm #'switch-context "b")
      (run-command wm #'last-context)
      (is (eq home (current-context wm)))
      (run-command wm #'last-context)
      (is (eq other (current-context wm))))))

(test last-context-cannot-return-to-a-collected-context
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a) (list :windows (list w))))
           (home (current-context wm))
           (left (find-context wm 2)))
      (run-command wm #'switch-context 2)
      (warnings-from (lambda () (detach-from-context wm (list w) left)))
      (run-command wm #'switch-context 1)
      (is (not (member left (context-sequence wm))) "the blank context was not collected")
      (let ((before (context-sequence wm)))
        (is (null (command-warnings wm #'last-context)))
        (is (eq home (current-context wm)))
        (is (equal before (context-sequence wm)))))))

(test last-context-does-nothing-on-a-new-wm-and-skips-a-context-the-user-never-entered
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((fresh (contexts-wm (list a)))
           (fresh-before (context-sequence fresh))
           (wm (contexts-wm (list a) (list :windows (list b))))
           (home (current-context wm)))
      (is (null (command-warnings fresh #'last-context)))
      (is (equal fresh-before (context-sequence fresh)))
      (is (eq (first fresh-before) (current-context fresh)))
      ;; B holds a window and was never current: not a place to return to
      (is (null (command-warnings wm #'last-context)))
      (is (eq home (current-context wm)))
      (run-command wm #'switch-context 3)
      (run-command wm #'last-context)
      (is (eq home (current-context wm)) "it entered the context nobody had visited"))))

(test a-context-made-current-by-closing-the-current-one-is-visited
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a) (list :windows (list b))))
           (pushed-into (find-context wm 2)))
      (is (= 1 (length (command-warnings wm #'close-context))) "a is orphaned")
      (is (eq pushed-into (current-context wm)))
      (run-command wm #'switch-context "c")
      (is (not (eq pushed-into (current-context wm))))
      (run-command wm #'last-context)
      (is (eq pushed-into (current-context wm))))))

(test a-context-kept-across-close-context-or-collection-names-nothing-afterwards
  (destructuring-bind (a w x) (adopted-windows :a :w :x)
    (let* ((wm (contexts-wm (list a)
                            (list :windows (list w))
                            (list :windows (list x))))
           (home (current-context wm))
           (closed (find-context wm 2))
           (collected (find-context wm 3)))
      (warnings-from (lambda () (run-command wm #'close-context closed)))
      (is (not (member closed (context-sequence wm))))
      (run-command wm #'switch-context collected)
      (warnings-from (lambda () (detach-from-context wm (list x) collected)))
      (run-command wm #'switch-context home)
      (is (not (member collected (context-sequence wm))))
      (let ((before (context-sequence wm)))
        (dolist (kept (list closed collected))
          (is (= 1 (length (command-warnings wm #'switch-context kept))))
          (is (equal before (context-sequence wm)))
          (is (eq home (current-context wm))))))))

;;; The adjacent commands

(test the-adjacent-commands-follow-the-sequence-not-the-recency-order
  (destructuring-bind (wa wb wc) (adopted-windows :a :b :c)
    (let* ((wm (contexts-wm (list wa)
                            (list :windows (list wb) :name "b")
                            (list :windows (list wc) :name "c")))
           (home (current-context wm))
           (context-c (find-context wm "c")))
      ;; recency order is now b A c, the sequence A b c
      (run-command wm #'switch-context "c")
      (run-command wm #'switch-context 1)
      (run-command wm #'switch-context "b")
      (run-command wm #'next-context)
      (is (eq context-c (current-context wm)) "it took the next in recency order")
      (run-command wm #'switch-context "b")
      (run-command wm #'previous-context)
      (is (eq home (current-context wm))))))

(test at-either-end-the-adjacent-commands-do-nothing
  (destructuring-bind (x) (adopted-windows :x)
    (let* ((wm (contexts-wm (list x)))
           (home (current-context wm))
           (before (membership-state wm)))
      (dolist (command (list #'previous-context #'move-to-previous-context
                             #'attach-to-previous-context
                             #'carry-to-previous-context))
        (is (null (command-warnings wm command))))
      (is (eq home (current-context wm)))
      (is (equal before (membership-state wm)))
      (switch-to-context wm (trailing-context wm))
      (let ((last (current-context wm))
            (before (membership-state wm)))
        (dolist (command (list #'next-context #'move-to-next-context
                               #'attach-to-next-context
                               #'carry-to-next-context))
          (is (null (command-warnings wm command))))
        (is (eq last (current-context wm)))
        (is (equal before (membership-state wm)))))))

(test move-to-next-context-from-the-last-used-context-fills-the-trailing-one-and-adds-a-new-one
  (destructuring-bind (x) (adopted-windows :x)
    (let* ((wm (contexts-wm (list x)))
           (home (current-context wm))
           (trailing (trailing-context wm))
           (*new-window-policy* :last))
      (is (null (command-warnings wm #'move-to-next-context)))
      (is (equal (list trailing) (window-contexts wm x)))
      (is (eq home (current-context wm)) "the user did not follow the window")
      (is (context-blank-p home))
      (is (= 3 (length (context-sequence wm))))
      (is (context-blank-p (trailing-context wm)))
      (is (not (eq trailing (trailing-context wm)))))))

(test attach-to-next-context-attaches-as-well-and-move-to-previous-context-moves
  (destructuring-bind (x y) (adopted-windows :x :y)
    (let* ((wm (contexts-wm (list x) (list :windows (list y) :name "b")))
           (home (current-context wm))
           (home-cell (presented-cell wm))
           (other (find-context wm "b"))
           (*new-window-policy* :last))
      (is (null (command-warnings wm #'attach-to-next-context)))
      (is (equal (list home other) (window-contexts wm x)))
      (is (equal (list 'share-h nil x) (cell-form wm)))
      (is (eq home (current-context wm)))
      (run-command wm #'switch-context "b")
      (is (null (command-warnings wm #'move-to-previous-context)))
      (is (equal (list home) (window-contexts wm y)))
      (is (equal (list 'share-h nil x y) (cell-tree-form home-cell)))
      (is (eq other (current-context wm)) "the user did not follow the window"))))

(test carry-to-next-context-moves-the-window-and-the-user-follows-it
  (destructuring-bind (x y) (adopted-windows :x :y)
    (let* ((wm (contexts-wm (list x y) (list :name "b")))
           (home (current-context wm))
           (other (find-context wm "b"))
           (*new-window-policy* :last))
      (is (null (command-warnings wm #'carry-to-next-context)))
      (is (equal (list other) (window-contexts wm x)))
      (is (eq other (current-context wm)) "the user followed the window")
      (is (eq x (primary-focus wm)))
      (is (null (command-warnings wm #'carry-to-previous-context)))
      (is (equal (list home) (window-contexts wm x)))
      (is (eq home (current-context wm)))
      (is (eq x (primary-focus wm))))))

(test carry-lands-in-the-adjacent-context-not-the-most-recent-one-holding-the-window
  (destructuring-bind (x y) (adopted-windows :x :y)
    (let* ((wm (contexts-wm (list x) (list :windows (list y) :name "b")
                            (list :windows (list x) :name "c")))
           (home (current-context wm))
           (other (find-context wm "b"))
           (*new-window-policy* :last))
      (switch-to-context wm (find-context wm "c"))
      (switch-to-context wm home)
      (is (null (command-warnings wm #'carry-to-next-context)))
      (is (eq other (current-context wm)))
      (is (eq x (primary-focus wm))))))

;;; Reordering the sequence

(test swap-context-next-and-previous-move-the-current-context-along-the-sequence
  (destructuring-bind (wa wb wc) (adopted-windows :a :b :c)
    (let* ((wm (contexts-wm (list wa)
                            (list :windows (list wb) :name "b")
                            (list :windows (list wc) :name "c")))
           (home (current-context wm))
           (b (find-context wm "b"))
           (c (find-context wm "c"))
           (trailing (trailing-context wm))
           (before (membership-state wm)))
      (is (null (command-warnings wm #'swap-context-next)))
      (is (equal (list b home c trailing) (context-sequence wm)))
      (run-command wm #'swap-context-next)
      (is (equal (list b c home trailing) (context-sequence wm)))
      (run-command wm #'swap-context-previous)
      (is (equal (list b home c trailing) (context-sequence wm)))
      (is (eq home (current-context wm)))
      (is (equal before (membership-state wm))))))

(test swap-context-stops-at-the-first-context-and-before-the-trailing-one
  (destructuring-bind (wa wb) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list wa) (list :windows (list wb) :name "b")))
           (before (context-state wm)))
      (is (null (command-warnings wm #'swap-context-previous)))
      (is (equal before (context-state wm)))
      (run-command wm #'switch-context "b")
      (let ((before (context-state wm)))
        (is (null (command-warnings wm #'swap-context-next)))
        (is (equal before (context-state wm))))
      (switch-to-context wm (trailing-context wm))
      (let ((before (context-state wm)))
        (dolist (command (list #'swap-context-next #'swap-context-previous))
          (is (null (command-warnings wm command))))
        (is (equal before (context-state wm)))))))

;;; Memberships through the commands

(test attach-window-with-an-explicit-window-attaches-it-to-the-current-context-and-focuses-it
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a) (list :windows (list w) :name "b")))
           (home (current-context wm))
           (other (find-context wm "b"))
           (*new-window-policy* :after-focused))
      (is (null (command-warnings wm #'attach-window w)))
      (is (equal (list 'share-h nil a w) (cell-form wm)))
      (is (eq w (primary-focus wm)))
      (is (equal (list home other) (window-contexts wm w)) "the window left its context"))))

(test move-window-with-the-same-source-and-destination-changes-nothing
  (destructuring-bind (a w b) (adopted-windows :a :w :b)
    (let* ((*new-window-policy* :last)
           (wm (contexts-wm (list a w) (list :windows (list b) :name "b")))
           (home (current-context wm))
           (before (membership-state wm)))
      (is (null (command-warnings wm #'move-window w home home)))
      (is (null (command-warnings wm #'move-window w)) "both default to the current context")
      (is (equal before (membership-state wm)))
      (is (equal (list home) (window-contexts wm w))))))

(test move-window-of-a-window-not-in-the-source-warns-and-attaches-nothing
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a) (list :windows (list w) :name "b")))
           (home (current-context wm))
           (destination (trailing-context wm))
           (before (membership-state wm)))
      (is (= 1 (length (command-warnings wm #'move-window w destination home))))
      (is (equal before (membership-state wm)))
      (is (null (intersection (list destination) (window-contexts wm w)))))))

(test attach-orphans-attaches-every-orphan-to-the-current-context
  (destructuring-bind (a o1 o2) (adopted-windows :a :o1 :o2)
    (let* ((wm (register-windows (contexts-wm (list a)) a o1 o2))
           (home (current-context wm))
           (*new-window-policy* :last))
      (is (equal (list o1 o2) (orphans wm)))
      (is (null (command-warnings wm #'attach-orphans)))
      (is (null (orphans wm)))
      (is (equal (list 'share-h nil a o1 o2) (cell-form wm)))
      (is (equal (list home) (window-contexts wm o2))))))

(test attach-orphans-brings-back-a-window-detached-from-its-only-context
  (destructuring-bind (a w b) (adopted-windows :a :w :b)
    (let ((wm (contexts-wm (list a w) (list :windows (list b) :name "b")))
          (*new-window-policy* :last))
      (is (= 1 (length (command-warnings wm #'detach-window w))) "the orphan warning")
      (is (equal (list w) (orphans wm)))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (null (command-warnings wm #'attach-orphans)))
      (is (null (orphans wm)))
      (is (equal (list 'share-h nil a w) (cell-form wm))))))

(test attach-window-with-a-window-kept-across-its-reap-warns-and-nothing-names-it-afterwards
  (with-test-root ((test-keymap))
    (with-zero-style
      (destructuring-bind (a w) (adopted-windows :a :w)
        (let ((wm (register-windows
                   (make-test-wm :tree (list 'share-h nil a w) :focus (list w a)
                                 :area '(0 0 100 50))
                   a w)))
          (setf (window-closed-p w) t)
          (reap-sent wm)
          (is (not (member w (wm-windows wm))))
          (let ((before (membership-state wm)))
            (is (= 1 (length (command-warnings wm #'attach-window w))))
            (is (equal before (membership-state wm))))
          (is (not (names-window-p wm w)))
          (let ((sent (append (manage-sent wm) (rendered wm))))
            (is (find :a sent :key #'second) "the control: a was planned and shown")
            (is (notany (lambda (request) (member (second request) '(:w :w-node))) sent)
                "a request names the reaped window")))))))

(test attach-window-in-the-mailbox-batch-after-a-closed-event-warns-and-attaches-nothing
  (with-test-root ((test-keymap))
    (destructuring-bind (a w) (adopted-windows :a :w)
      (let ((wm (contexts-wm (list a) (list :windows (list w) :name "b"))))
        (setf (window-closed-p w) t)
        (let ((sent (manage-after-posting wm (lambda () (attach-window w)))))
          (is (= 1 (count :warning sent :key #'first)))
          (is (warning-names-p sent "not an adopted, open window"))
          (is (= 1 (count :destroy-node sent :key #'first)) "reap removed it")
          (is (not (member w (wm-windows wm))))
          (is (not (names-window-p wm w)))
          (is (equal (list 'share-h nil a) (cell-form wm)))
          (is (null (window-contexts wm w))))))))

(test attach-window-to-a-hidden-context-in-the-batch-after-an-announcement-warns-and-adoption-places-it-in-the-current-one
  (with-test-root ((test-keymap))
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((fresh (make-window :fresh :fresh-node))
             (wm (register-windows (contexts-wm (list a) (list :windows (list b) :name "b"))
                                   a b fresh))
             (home (current-context wm))
             (hidden (find-context wm "b"))
             (*new-window-policy* :last))
        (let ((sent (manage-after-posting wm (lambda () (attach-window fresh hidden)))))
          (is (= 1 (count :warning sent :key #'first)))
          (is (warning-names-p sent "not an adopted, open window"))
          (is (equal (list home) (window-contexts wm fresh)) "it is in the hidden one too")
          (is (equal (list 'share-h nil b) (cell-tree-form (second (wm-cells wm))))
              "the hidden context gained it")
          (is (not (orrery.wm::window-new-p fresh))))))))

(test move-window-and-detach-window-on-a-closed-window-reap-has-not-removed-warn-and-change-nothing
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a w) (list :windows (list w) :name "b")))
           (home (current-context wm))
           (other (find-context wm "b")))
      (setf (window-closed-p w) t)
      (let ((before (membership-state wm)))
        (is (= 1 (length (command-warnings wm #'move-window w other home))))
        (is (= 1 (length (command-warnings wm #'detach-window w home))))
        (is (equal before (membership-state wm)))
        (is (equal (list home other) (window-contexts wm w))))
      (reap-sent wm)
      (is (not (names-window-p wm w)) "reap left it somewhere"))))

(test commands-on-the-focused-window-do-nothing-silently-without-a-focus
  (let* ((wm (make-test-wm :contexts '((:name "b"))))
         (before (membership-state wm))
         (sequence (context-sequence wm)))
    (dolist (command (list #'attach-window #'detach-window #'move-window
                           #'move-to-next-context #'attach-to-next-context
                           #'move-to-previous-context #'attach-to-previous-context
                           #'carry-to-next-context #'carry-to-previous-context))
      (is (null (command-warnings wm command))))
    (is (equal before (membership-state wm)))
    (is (equal sequence (context-sequence wm)))))

;;; Attaching a held window focuses it (SL-042 PHASE-04, VT-1; DEC-380).

(test attaching-a-held-window-focuses-it
  ;; rejects: the old no-op that left the keyboard where it was.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a b)))
           (before (cell-form wm)))
      (is (eq a (primary-focus wm)) "fixture: the keyboard is not on a")
      (is (null (command-warnings wm #'attach-window b)))
      (is (eq b (primary-focus wm)) "attaching a held window did not focus it")
      (is (equal before (cell-form wm)) "attaching a held window changed the cell"))))

(test attaching-a-held-minimised-window-restores-and-focuses-it
  ;; rejects: leaving the mark on and the keyboard elsewhere.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((wm (contexts-wm (list a b))))
      (minimise-item wm (presented-cell wm) b)
      (is (equal '(:on) (marks-in-cells wm b :minimised)) "fixture: b is not minimised")
      (is (null (command-warnings wm #'attach-window b)))
      (is (eq b (primary-focus wm)) "attaching a held minimised window did not focus it")
      (is (equal '(nil) (marks-in-cells wm b :minimised))
          "attaching a held minimised window did not restore it"))))

(test attaching-a-window-in-a-held-minimised-container-restores-it
  ;; rejects: restoring the window without its container, or focusing neither.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a (list 'share-v nil b))
                             :focus (list a)
                             :area '(0 0 100 100)))
           (cell (presented-cell wm)))
      (register-windows wm a b)
      (let ((container (group-of wm :b)))
        (minimise-item wm cell container)
        (is-marks '(:minimised :on) (window-marks (cell-tree cell) container))
        (is (null (command-warnings wm #'attach-window b)))
        (is (eq b (primary-focus wm))
            "attaching a window in a minimised container did not focus it")
        (is-marks '() (window-marks (cell-tree cell) container))
        (is (not (member b (cell-suppressed-windows cell)))
            "the minimised container still suppresses b")))))

(test attaching-a-held-float-shows-the-floats
  ;; rejects: focusing a float of a hidden tier without showing the tier.
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let ((wm (make-test-wm :tree (list 'share-h nil a)
                            :floating (floats-in-box f)
                            :focus (list a)
                            :area '(0 0 100 100))))
      (register-windows wm a f)
      (setf (tier-shown-p :floats wm) nil)
      (is-false (tier-shown-p :floats wm) "fixture: the floats are shown")
      (is (null (command-warnings wm #'attach-window f)))
      (is-true (tier-shown-p :floats wm)
               "attaching a held float did not show the floats")
      (is (eq f (primary-focus wm)) "attaching a held float did not focus it"))))

(test attaching-a-held-closed-window-is-refused
  ;; rejects: the generic attach refusal instead of focus-window's closed refusal.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a b)))
           (before (cell-form wm)))
      (setf (window-closed-p b) t)
      (let ((warnings (command-warnings wm #'attach-window b)))
        (is (= 1 (length warnings)) "the refusal did not warn once: ~S" warnings)
        (is (search "has closed" (first warnings))
            "the refusal is not focus-window's: ~S" warnings))
      (is (eq a (primary-focus wm)) "a refused attach moved the focus")
      (is (equal before (cell-form wm)) "a refused attach changed the cell"))))

(test attaching-a-held-window-ends-a-pending-gesture
  ;; rejects: attaching a held window leaving a pending switch pending.
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a b)))
           (seat (wm-seat wm)))
      (run-command wm #'switch-window)
      (is (not (null (seat-switch seat))) "fixture: no pending switch")
      (is (null (command-warnings wm #'attach-window b)))
      (is (null (seat-switch seat))
          "attaching a held window left the pending switch")
      (is (eq '*root-keymap* (seat-keymap seat))
          "attaching a held window left the seat in its mode")
      (is (eq b (primary-focus wm)) "attaching a held window did not focus it"))))

(test attaching-a-window-not-held-keeps-a-pending-gesture
  ;; rejects: ending a pending gesture merely because a window was attached.
  (destructuring-bind (a b w) (adopted-windows :a :b :w)
    (let* ((wm (contexts-wm (list a b) (list :windows (list w) :name "other")))
           (seat (wm-seat wm)))
      (run-command wm #'switch-window)
      (let ((switch (seat-switch seat)))
        (is (not (null switch)) "fixture: no pending switch")
        (is (null (command-warnings wm #'attach-window w)))
        (is (eq switch (seat-switch seat))
            "attaching a window not held ended the pending switch")
        (is (member w (cell-windows (presented-cell wm)))
            "the window was not attached to the current context")))))

(test attaching-into-another-context-that-holds-the-window-changes-nothing
  ;; rejects: switching to the target or moving the keyboard when it already holds it.
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let* ((wm (contexts-wm (list a) (list :windows (list w) :name "other")))
           (home (current-context wm))
           (other (find-context wm "other"))
           (before (cell-form wm))
           (other-before (cell-tree-form (cell-of wm other)))
           (focus (primary-focus wm)))
      (is (null (command-warnings wm #'attach-window w other)))
      (is (eq home (current-context wm)) "attaching into another context switched to it")
      (is (eq focus (primary-focus wm)) "attaching into another context moved the focus")
      (is (equal before (cell-form wm)) "the current context changed")
      (is (equal other-before (cell-tree-form (cell-of wm other)))
          "the other context's windows changed"))))

;;; focus-window: the current context when it holds the window, else the most
;;; recently used one that does; an orphan is refused (DEC-179).

(test focus-window-in-the-current-context-focuses-it-there
  (destructuring-bind (a b w) (adopted-windows :a :b :w)
    (let* ((wm (contexts-wm (list a b) (list :windows (list w b) :name "b")))
           (home (current-context wm)))
      (is (null (command-warnings wm #'focus-window b)))
      (is (eq home (current-context wm)) "it held the window, so it stays")
      (is (eq b (primary-focus wm))))))

(test focus-window-elsewhere-switches-to-the-most-recent-context-holding-it
  (destructuring-bind (a w x y) (adopted-windows :a :w :x :y)
    (let* ((wm (contexts-wm (list a)
                            (list :windows (list x w) :name "b")
                            (list :windows (list y w) :name "c")))
           (b (find-context wm "b"))
           (c (find-context wm "c"))
           (home (current-context wm)))
      (is (null (command-warnings wm #'focus-window w)))
      (is (eq b (current-context wm)))
      (is (eq w (primary-focus wm)))
      (switch-to-context wm c)
      (switch-to-context wm home)
      (is (null (command-warnings wm #'focus-window w)))
      (is (eq c (current-context wm)) "recency, not the sequence, chooses")
      (is (eq w (primary-focus wm))))))

(test focus-window-of-an-orphan-warns-and-changes-nothing
  (destructuring-bind (a orphan) (adopted-windows :a :orphan)
    (let* ((wm (contexts-wm (list a) (list :windows (list a) :name "b")))
           (before (membership-state wm))
           (home (current-context wm)))
      (register-windows wm orphan)
      (is (= 1 (length (command-warnings wm #'focus-window orphan))))
      (is (eq home (current-context wm)))
      (is (equal before (membership-state wm))))))

(test focus-window-discards-a-pending-switch-without-committing-it
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (contexts-wm (list a b)))
           (seat (current-seat wm)))
      (run-command wm #'switch-window)
      (is (not (null (seat-switch seat))))
      (is (null (command-warnings wm #'focus-window a)))
      (is (null (seat-switch seat)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (equal (list a b) (seat-focus-history seat (presented-cell wm)))))))

;;; raise-or-run: cycle an application's windows in the WM's order, or start it
;;; (IMP-071).

(defun raise-or-run-spawns (wm app-id &rest more)
  "The command lines RAISE-OR-RUN of APP-ID on WM spawned, with SPAWN stubbed; MORE
are its arguments after the command."
  (let ((spawned '()))
    (call-with-definitions
     (list (cons 'spawn (lambda (command) (push command spawned))))
     (lambda () (apply #'run-command wm #'raise-or-run app-id "start-it" more)))
    spawned))

(test raise-or-run-without-a-window-of-the-app-starts-it
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (contexts-wm (list a)))
           (before (membership-state wm)))
      (is (equal '("start-it") (raise-or-run-spawns wm "kitty")))
      (is (equal before (membership-state wm))))))

(test raise-or-run-from-another-app-focuses-the-first-window-of-the-app
  (destructuring-bind (a) (adopted-windows :a)
    (destructuring-bind (k1 k2) (windows-of-app "kitty" :k1 :k2)
      (let ((wm (contexts-wm (list a) (list :windows (list k1 k2) :name "b"))))
        (is (null (raise-or-run-spawns wm "kitty")))
        (is (eq (find-context wm "b") (current-context wm)))
        (is (eq k1 (primary-focus wm)))))))

(test raise-or-run-from-a-window-of-the-app-focuses-the-next-and-wraps
  (destructuring-bind (a) (adopted-windows :a)
    (destructuring-bind (k1 k2) (windows-of-app "kitty" :k1 :k2)
      (let ((wm (contexts-wm (list a k1) (list :windows (list k2) :name "b"))))
        (setf (seat-focus (current-seat wm) (presented-cell wm)) k1)
        (is (null (raise-or-run-spawns wm "kitty")))
        (is (eq k2 (primary-focus wm)))
        (is (eq (find-context wm "b") (current-context wm)))
        (is (null (raise-or-run-spawns wm "kitty")))
        (is (eq k1 (primary-focus wm)) "the last wraps to the first")))))

(test raise-or-run-ignores-the-case-of-an-app-id
  (destructuring-bind (a) (adopted-windows :a)
    (destructuring-bind (k) (windows-of-app "Kitty" :k)
      (let ((wm (contexts-wm (list a k))))
        (is (null (raise-or-run-spawns wm "kitty")))
        (is (eq k (primary-focus wm)))))))

(test raise-or-run-passes-over-an-orphan-of-the-app
  (destructuring-bind (a) (adopted-windows :a)
    (destructuring-bind (orphan) (windows-of-app "kitty" :orphan)
      (let ((wm (contexts-wm (list a))))
        (register-windows wm a orphan)
        (let ((before (membership-state wm)))
          (is (equal '("start-it") (raise-or-run-spawns wm "kitty")))
          (is (equal before (membership-state wm))))))))

;;; Lookups by id (design § Arguments → Lookups). Production ids are strings,
;;; so the WM mints strings and each lookup gets a fresh copy: EQUAL, not EQ.

(test context-by-id-finds-each-context-by-an-equal-id
  (let* ((wm (make-test-wm :minter (string-minter)
                           :contexts '((:tree (share-h () x) :name "web"))))
         (contexts (context-sequence wm)))
    (is (<= 2 (length contexts)))
    (dolist (context contexts)
      (let ((id (orrery.wm::context-id context)))
        (is (stringp id))
        (is (eq context (context-by-id wm (copy-seq id)))
            "no context found for a copy of the id ~S" id)))))

(test context-by-id-knows-nothing-of-an-unknown-id-a-position-or-a-removed-context
  (let* ((wm (make-test-wm :minter (string-minter)
                           :contexts '((:tree (share-h () x) :name "web"))))
         (web (find-context wm "web"))
         (web-id (orrery.wm::context-id web)))
    (is (null (context-by-id wm "nope")))
    (is (null (context-by-id wm 1)) "a position is not an id")
    (is (null (context-by-id wm nil)))
    (remove-context wm web)
    (is (null (context-by-id wm (copy-seq web-id))) "a removed context")))

(test window-by-id-finds-only-an-attachable-window
  (let* ((open (identified-window "w1"))
         (announced (identified-window "w2" :adopted-p nil))
         (closed (identified-window "w3"))
         (stranger (identified-window "w4"))
         (wm (make-test-wm)))
    (register-windows wm open announced closed)
    (setf (window-closed-p closed) t)
    (is (eq open (window-by-id wm (copy-seq "w1"))) "an adopted open window")
    (is (null (window-by-id wm "w2")) "a window river announced, not adopted")
    (is (null (window-by-id wm "w3")) "a window river closed")
    (is (null (window-by-id wm (window-id stranger))) "a window not in the WM's list")
    (is (null (window-by-id wm "nope")))))

;;; Floating: a window that floats is a member of its cell, so a context holding
;;; only floats is not blank, a float is counted, listed, focused and detached
;;; like a tile. The fixture floats in the current cell, each at *FLOAT-BOX*.

(test a-context-whose-only-window-floats-is-not-blank-and-survives-tidying
  (destructuring-bind (f) (adopted-windows :f)
    (let* ((wm (make-test-wm :tree '(share-h ()) :floating (floats-in-box f)
                             :contexts '((:name "web"))))
           (home (current-context wm)))
      (is-false (context-blank-p home))
      (switch-to-context wm (find-context wm "web"))
      (is (eq home (find-context wm home))
          "the context left behind, holding only a float, was collected as blank"))))

(test removing-a-context-counts-its-floats-among-the-orphans
  (destructuring-bind (a b c f g) (adopted-windows :a :b :c :f :g)
    (let ((wm (make-test-wm :tree (list 'share-h nil a b) :floating (floats-in-box f g)
                            :contexts (list (list :tree (list 'share-h nil a c))))))
      (register-windows wm a b c f g)
      ;; the home context alone holds b, f and g
      (let ((warnings (warnings-from (lambda () (remove-context wm (current-context wm))))))
        (is (= 1 (length warnings)))
        (is (search "3 window" (first warnings))
            "the warning does not count the floats: ~S" warnings)))))

(test the-contexts-query-lists-a-contexts-floats-after-its-tiles
  (let* ((a (identified-window "a"))
         (b (identified-window "b"))
         (f (identified-window "f"))
         (g (identified-window "g"))
         (wm (make-test-wm :tree (list 'share-h nil a b) :floating (floats-in-box g f)))
         (item (first (served-items wm "contexts"))))
    (is (equal '("a" "b" "g" "f") (array-list (item-field item "windows"))))))

(test detaching-the-focused-float-removes-its-entry-and-focus-falls-to-the-next-window
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :floating (floats-in-box f)
                            :focus (list a f))))
      (register-windows wm a f)
      (is (eq f (primary-focus wm)) "fixture: the float is focused")
      (warnings-from (lambda () (detach-from-context wm (list f) (current-context wm))))
      (is (null (floating-form (presented-cell wm))))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (eq a (primary-focus wm)))
      (is (equal (list f) (orphans wm))))))

(test a-click-on-a-float-focuses-it
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :floating (floats-in-box f)
                            :focus (list a))))
      (run-command wm #'click-focus (first (wm-seats wm)) f)
      (is (eq f (primary-focus wm))))))

(test focus-history-follows-membership-when-a-focused-float-is-detached
  (destructuring-bind (a b f) (adopted-windows :a :b :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :floating (floats-in-box f)
                             :focus (list a b)))
           (seat (first (wm-seats wm))))
      (register-windows wm a b f)
      (run-command wm #'click-focus seat f)
      (is (eq f (primary-focus wm)) "fixture: the float was focused")
      (warnings-from (lambda () (detach-from-context wm (list f) (current-context wm))))
      (is (seat-history seat))
      (is (every (lambda (occurrence)
                   (member (occurrence-window occurrence)
                           (cell-windows (occurrence-cell occurrence))))
                 (seat-history seat))
          "a history entry names a window its cell no longer holds"))))

(test a-clients-zoom-request-clears-the-mark-on-a-floating-occurrence-as-on-a-tiled-one
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let ((wm (make-test-wm :tree (list 'share-h nil a)
                            :floating (floats-in-box (list f :maximized :on :fullscreen :on)))))
      (mark-in-cell (presented-cell wm) a :maximized :on)
      (run-command wm #'orrery.wm::client-requests wm f :maximized t)
      (run-command wm #'orrery.wm::client-requests wm a :maximized t)
      (is-marks '(:fullscreen :on) (cdr (first (floating-form (presented-cell wm)))))
      (is-marks '() (window-marks (cell-tree (presented-cell wm)) a)))))

;;; Where a window enters the tree (SL-016 PHASE-09). A new or attached window
;;; goes after the most recent tile, whether a tile or a float has the focus now.
;;; Each test sets the context's own policy: none reads the default.

(defun entry-position-in-current (wm policy)
  "The position the current context of WM, its policy set to POLICY, gives a window
entering its cell for the primary seat; the cell's hint is taken."
  (let ((context (current-context wm)))
    (setf (context-new-window-policy context) policy)
    (entry-position context (cell-of wm context) (current-seat wm))))

(defun wm-focused-on-a-float (&key (focus '(b a f)))
  "A WM whose current cell tiles a and b and floats f, the primary seat's focus
history FOCUS, the most recent last, and the windows f, a and b it holds."
  (let* ((names '(a b f))
         (by-name (apply #'windows-by-name names)))
    (destructuring-bind (a b f) (windows-named names by-name)
      (let ((wm (make-test-wm :tree (list 'share-h nil a b) :floating (floats-in-box f)
                              :focus (windows-named focus by-name))))
        (values (register-windows wm a b f) a b f)))))

(test entry-position-after-focused-follows-a-focused-tile
  (multiple-value-bind (wm a) (wm-focused-on-a-float :focus '(b a))
    (is (equal (list :after a) (entry-position-in-current wm :after-focused)))))

(test entry-position-after-focused-follows-the-tile-focused-before-a-float
  (multiple-value-bind (wm a) (wm-focused-on-a-float)
    (is (equal (list :after a) (entry-position-in-current wm :after-focused)))))

(test entry-position-after-focused-is-last-when-a-float-is-focused-and-no-tile-ever-was
  (let ((wm (wm-focused-on-a-float :focus '(f))))
    (is (eq :last (entry-position-in-current wm :after-focused)))))

(test entry-position-without-a-seat-has-no-recent-tile-and-is-last
  (let* ((wm (wm-focused-on-a-float))
         (context (current-context wm)))
    (setf (context-new-window-policy context) :after-focused)
    (is (eq :last (entry-position context (cell-of wm context) nil)))))

(test entry-position-with-a-hint-on-the-focused-tile-splits-beside-it
  (multiple-value-bind (wm a) (wm-focused-on-a-float :focus '(b a))
    (set-hint (presented-cell wm) a :bottom)
    (is (equal (list :beside a :bottom) (entry-position-in-current wm :after-focused)))
    (is (null (cell-hint (presented-cell wm))) "the hint was not taken")))

(test entry-position-with-a-hint-on-the-tile-focused-before-a-float-splits-beside-it
  (multiple-value-bind (wm a) (wm-focused-on-a-float)
    (set-hint (presented-cell wm) a :bottom)
    (is (equal (list :beside a :bottom) (entry-position-in-current wm :after-focused)))
    (is (null (cell-hint (presented-cell wm))) "the hint was not taken")))

(test entry-position-lapses-and-takes-a-hint-when-a-float-is-focused-and-no-tile-ever-was
  (multiple-value-bind (wm a) (wm-focused-on-a-float :focus '(f))
    (set-hint (presented-cell wm) a :bottom)
    (is (eq :last (entry-position-in-current wm :after-focused)))
    (is (null (cell-hint (presented-cell wm))) "the lapsed hint stayed")))

(test a-window-adopted-while-a-float-has-the-focus-lands-after-the-most-recent-tile-and-takes-the-focus
  (multiple-value-bind (wm a b f) (wm-focused-on-a-float)
    (let* ((w (first (adopted-windows :w)))
           (seat (current-seat wm))
           (cell (presented-cell wm)))
      (setf (context-new-window-policy (current-context wm)) :after-focused)
      (is (eq f (primary-focus wm)) "fixture: the float has the focus")
      (is (eq a (recent-tile (seat-focus-history seat cell) (cell-tree cell)))
          "fixture: the most recent tile is a")
      (is (place-in-cell wm seat (list w) (cell-of wm)))
      (is (equal (list 'share-h nil a w b) (cell-form wm)) "the window is not in the tree after a")
      (is (equal (list f) (mapcar #'car (floating-form cell))) "the floating list changed")
      (is (eq w (primary-focus wm))))))

;;; The arrival tail both ways in share.

(test a-window-arriving-in-the-current-context-takes-the-focus-there
  (multiple-value-bind (wm a b) (wm-focused-on-a-float :focus '(a))
    (declare (ignore a))
    (window-arrived wm (current-seat wm) b (cell-of wm))
    (is (eq b (primary-focus wm)))))

(test a-window-arriving-in-another-context-is-remembered-last-there
  (destructuring-bind (a y) (adopted-windows :a :y)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                             :contexts '((:tree (share-h () x) :focus (x)))))
           (seat (current-seat wm))
           (cell (second (wm-cells wm))))
      (register-windows wm a y)
      (window-arrived wm seat y (cell-of wm 2))
      (is (equal (list 'x y) (seat-focus-history seat cell)))
      (is (eq 'x (seat-focus seat cell)) "the focus there changed")
      (is (eq a (primary-focus wm))))))

(test a-window-arriving-in-the-trailing-context-makes-a-new-trailing-one
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a)))
           (trailing (trailing-context wm))
           (before (length (context-sequence wm))))
      (edit-tree (cell-of wm trailing) (lambda (tree) (tree-insert tree a :last)))
      (window-arrived wm (current-seat wm) a (cell-of wm trailing))
      (is (= (1+ before) (length (context-sequence wm))))
      (is (context-blank-p (trailing-context wm)))
      (is (not (eq trailing (trailing-context wm)))))))

;;; Context moves carry the whole occurrence, its layer included.

(test moving-a-float-to-a-context-that-does-not-hold-it-floats-it-there-with-its-box-and-marks
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a f)
                             :floating (floats-in-box (list f :maximized :on))
                             :contexts '((:tree (share-h () x) :focus (x)))))
           (source (presented-cell wm))
           (cell (second (wm-cells wm)))
           (seat (current-seat wm)))
      (register-windows wm a f)
      (is (null (warnings-from (lambda ()
                                 (move-window-to-cell wm seat f (cell-of wm (find-context wm 2))
                                                         (cell-of wm))))))
      (is (equal (list f) (mapcar #'car (floating-form cell))) "it did not float there")
      (is-marks '(:maximized :on) (cdr (first (floating-form cell))))
      (is (equalp (apply #'rect *float-box*) (floating-box cell f)))
      (is (equal '(share-h () x) (cell-tree-form cell)) "it entered the tree")
      (is (null (floating-form source)) "it still floats in the source")
      (is (equal (list a) (tree-windows (cell-tree source))))
      (is (equal (list (find-context wm 2)) (window-contexts wm f)))
      (is (equal (list 'x f) (seat-focus-history seat cell))
          "it is remembered last there, as an attached tile is"))))

(test moving-a-float-to-the-current-context-floats-it-there-and-focuses-it
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                             :contexts (list (list :tree '(share-h () x) :focus '(x)
                                                   :floating (floats-in-box
                                                              (list f :fullscreen :on))))))
           (other (find-context wm 2))
           (cell (presented-cell wm)))
      (register-windows wm a f)
      (move-window-to-cell wm (current-seat wm) f (cell-of wm) (cell-of wm other))
      (is (equal (list f) (mapcar #'car (floating-form cell))))
      (is-marks '(:fullscreen :on) (cdr (first (floating-form cell))))
      (is (equal (list 'share-h nil a) (cell-form wm)))
      (is (eq f (primary-focus wm)))
      (is (null (floating-form (cell-of wm other)))))))

(test moving-a-float-to-a-context-that-holds-it-as-a-tile-leaves-the-tile-its-own-marks
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a f)
                             :floating (floats-in-box (list f :fullscreen :on))
                             :contexts (list (list :tree (list 'share-h nil f 'x) :focus '(x)))))
           (cell (second (wm-cells wm))))
      (register-windows wm a f)
      (mark-in-cell cell f :maximized :on)
      (move-window-to-cell wm (current-seat wm) f (cell-of wm (find-context wm 2)) (cell-of wm))
      (is (equal (list 'share-h nil f 'x) (cell-tree-form cell)) "it stopped being a tile")
      (is (null (floating-form cell)))
      (is (null (floating-form (presented-cell wm))) "it is still in the source")
      (is (equal '(nil) (marks-in-cells wm f :fullscreen)) "the source's marks travelled")
      (is (equal '(:on) (marks-in-cells wm f :maximized))))))

(test attaching-a-window-that-floats-in-another-context-puts-it-in-the-tree-unmarked
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                             :contexts (list (list :tree '(share-h () x) :focus '(x)
                                                   :floating (floats-in-box
                                                              (list f :maximized :on))))))
           (other (find-context wm 2)))
      (register-windows wm a f)
      (setf (context-new-window-policy (current-context wm)) :last)
      (is (attach-to-context wm (current-seat wm) (list f) (current-context wm)))
      (is (equal (list 'share-h nil a f) (cell-form wm)) "it did not enter the tree")
      (is (null (floating-form (presented-cell wm))))
      (is (equal '(nil :on) (marks-in-cells wm f :maximized))
          "the new occurrence is marked, or the float elsewhere lost its marks")
      (is (equal (list f) (mapcar #'car (floating-form (cell-of wm other))))
          "the float elsewhere changed"))))

(test a-move-of-a-float-whose-arrival-signals-leaves-the-window-in-the-source-only
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a f)
                             :floating (floats-in-box f)
                             :contexts '((:tree (share-h () x) :focus (x)))))
           (seat (current-seat wm))
           (source (presented-cell wm))
           (cell (second (wm-cells wm))))
      (register-windows wm a f)
      ;; the box a float needs is gone, so entering a floating list signals
      (setf (floating-box source f) nil)
      (signals error (add-floating cell (child f 1)))
      (signals error (move-window-to-cell wm seat f (cell-of wm (find-context wm 2)) (cell-of wm)))
      (is (equal (list f) (mapcar #'car (floating-form source))))
      (is (equal '(share-h () x) (cell-tree-form cell)))
      (is (null (floating-form cell)))
      (is (not (member f (seat-focus-history seat cell)))))))

;;; Moving a container between contexts: move-items-to-cell, called
;;; through move-container. The source is the current context,
;;; tiling *MOVING-SOURCE*; the destination is the context named "dest".

(defparameter *moved-names* '(:b :c :d :g)
  "The windows of the container the tests move, in tree order.")

(defparameter *moved-form* '(master-stack (:ratio 3/5) :b (share-v () :c :d) :g)
  "The container of *MOVING-SOURCE* as a literal.")

(test a-container-arrives-as-one-child-with-its-rule-and-params-and-the-source-keeps-the-rest
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x) :policy :last))
         (arrived nil))
    (is (null (warnings-from (lambda () (setf arrived (move-container wm))))))
    (is (equal *moved-names* (mapcar #'window-proxy arrived)))
    (is (equal `(share-h () :x ,*moved-form*) (cell-proxy-form (destination-cell wm))))
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))))

(test an-arriving-container-keeps-its-ids-and-no-id-is-in-both-trees
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (moved-ids (tree-container-ids (moving-container wm))))
    (move-container wm)
    (let ((destination-ids (tree-container-ids (cell-tree (destination-cell wm))))
          (source-ids (tree-container-ids (cell-tree (presented-cell wm)))))
      (is (subsetp moved-ids destination-ids))
      (is (equal moved-ids
                 (tree-container-ids
                  (child-item (car (last (container-children
                                          (cell-tree (destination-cell wm))))))))
          "the moved subtree has its own ids, in its own places")
      (is (null (intersection destination-ids source-ids))))))

(test a-window-the-destination-tiles-stays-with-its-marks-and-history-place-and-the-rest-arrive
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x :g)
                                :destination-focus '(:g :x) :policy :last))
         (g (first (registered-windows wm :g)))
         (destination (destination-cell wm))
         (moved-id (container-id (moving-container wm))))
    (mark-in-cell (presented-cell wm) g :maximized :on)
    (mark-in-cell destination g :fullscreen :on)
    (is (equal '(:b :c :d) (mapcar #'window-proxy (move-container wm))))
    (is (equal '(share-h () :x :g (master-stack (:ratio 3/5) :b (share-v () :c :d)))
               (cell-proxy-form destination)))
    (is (equal moved-id (container-id (child-item (car (last (container-children
                                                              (cell-tree destination))))))))
    (is (equal '(:fullscreen :on) (window-marks (cell-tree destination) g)))
    (is (equal '(:x :g :b :c :d) (seat-history-names (current-seat wm) destination)))
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))))

(test a-window-the-destination-floats-stays-floating
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)
                                :destination-floating '(:g) :destination-focus '(:x :g)
                                :policy :last))
         (g (first (registered-windows wm :g)))
         (destination (destination-cell wm))
         (moved-id (container-id (moving-container wm))))
    (mark-in-cell (presented-cell wm) g :maximized :on)
    (mark-in-cell destination g :fullscreen :on)
    (is (equal '(:b :c :d) (mapcar #'window-proxy (move-container wm))))
    (is (equal moved-id (container-id (child-item (car (last (container-children
                                                              (cell-tree destination))))))))
    (is (equal (list (list g :fullscreen :on)) (floating-form destination)))
    (is (equal '(:g :x :b :c :d) (seat-history-names (current-seat wm) destination)))
    (is (equal '(share-h () :x (master-stack (:ratio 3/5) :b (share-v () :c :d)))
               (cell-proxy-form destination)))
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))))

(test when-the-destination-holds-every-window-its-tree-and-hint-are-unchanged-and-the-source-loses-them
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x :b :c :d :g)
                                :destination-focus '(:x)))
         (destination (destination-cell wm)))
    (hint-destination wm :x)
    (is (null (move-container wm)))
    (is (equal '(share-h () :x :b :c :d :g) (cell-proxy-form destination)))
    (is (equal (list (first (registered-windows wm :x)) :bottom)
               (hint-data (cell-hint destination))))
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))))

(test the-destinations-hint-places-the-container-and-is-taken
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x :y)
                                :destination-focus '(:x) :policy :last))
         (destination (destination-cell wm)))
    (hint-destination wm :x)
    (move-container wm)
    (is (equal `(share-h () (share-v () :x ,*moved-form*) :y)
               (cell-proxy-form destination)))
    (is (null (cell-hint destination)))))

(test the-destinations-policy-places-the-container-when-there-is-no-hint
  (let ((wm (container-move-wm :destination-tree '(share-h () :x :y)
                               :destination-focus '(:x) :policy :after-focused)))
    (move-container wm)
    (is (equal `(share-h () :x ,*moved-form* :y) (cell-proxy-form (destination-cell wm))))))

(test arriving-windows-carry-their-source-marks
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (destructuring-bind (b d) (registered-windows wm :b :d)
      (mark-in-cell source b :maximized :on)
      (mark-in-cell source d :fullscreen :on)
      (move-container wm)
      (let ((tree (cell-tree (destination-cell wm))))
        (is (equal '(:maximized :on) (window-marks tree b)))
        (is (equal '(:fullscreen :on) (window-marks tree d)))))))

(test a-window-moved-to-another-context-lands-open
  (let* ((wm (container-move-wm
              :source-tree '(share-h () (:minimised :a) (:minimised :f) :e)
              :destination-tree '(share-h () :x)))
         (source (presented-cell wm))
         (a (first (registered-windows wm :a)))
         (f (first (registered-windows wm :f))))
    (float-item source f (apply #'rect *float-box*))
    (mark-in-cell source a :fullscreen :on)
    (mark-in-cell source f :fullscreen :on)
    (is (equal '(:on) (marks-in-cells wm a :minimised))
        "fixture: the tile starts minimised")
    (is (equal '(:on) (marks-in-cells wm f :minimised))
        "fixture: the float starts minimised")
    (dolist (window (list a f))
      (move-window-to-cell wm (current-seat wm) window (cell-of wm (destination-context wm))
                              (cell-of wm))
      (is (equal '(nil) (marks-in-cells wm window :minimised))
          "a moved window arrived minimised")
      (is (equal '(:on) (marks-in-cells wm window :fullscreen))
          "a moved window lost its zoom"))))

(test a-window-moved-to-a-context-that-holds-it-minimised-opens-there
  ;; The destination already holds a, minimised: the move only detaches the
  ;; source's occurrence, and the destination's opens, as an arrival does.
  (let* ((wm (container-move-wm
              :source-tree '(share-h () :a :e)
              :destination-tree '(share-h () :x (:minimised :a))))
         (a (first (registered-windows wm :a))))
    (is (equal '(nil :on) (marks-in-cells wm a :minimised)) "fixture")
    (is (eq :detached (move-window-to-cell wm (current-seat wm) a
                                           (cell-of wm (destination-context wm))
                                              (cell-of wm))))
    (is (equal '(nil) (marks-in-cells wm a :minimised)))))

(test a-container-moved-to-another-context-opens-what-it-holds
  ;; a run of a window and a container, so that each kind of item is opened
  (let* ((wm (container-move-wm
              :source-tree '(share-h () (:minimised :a)
                             (:minimised (master-stack (:ratio 3/5) (:minimised :b)
                                          (share-v () (:minimised :c) :d) :g))
                             :e)
              :destination-tree '(share-h () :x))))
    (destructuring-bind (a c) (registered-windows wm :a :c)
      (mark-in-cell (presented-cell wm) c :fullscreen :on)
      (move-items wm (list a (moving-container wm)))
      (is (equal '(share-h () :x :a
                   (master-stack (:ratio 3/5) :b (share-v () :c :d) :g))
                 (cell-proxy-form (destination-cell wm))))
      (is (equal '(:on) (marks-in-cells wm c :fullscreen)) "the zoom mark is lost"))))

(test a-moved-container-opens-the-windows-the-destination-holds-unless-minimised-in-the-source
  ;; g is minimised itself in the source, so the destination's stays as it is; b opens,
  ;; whether its container is minimised in the source or not, and with it the one that
  ;; holds it in the destination, whose other window, y, stays minimised
  (loop for (source arrivals destination) in
        '(((share-v () :b (:minimised :g) :c) (:c)
           (share-h () :x (share-v () :b (:minimised :y)) (:minimised :g) :c))
          ((:minimised (share-v () :b (:minimised :g) :c)) (:c)
           (share-h () :x (share-v () :b (:minimised :y)) (:minimised :g) :c))
          ;; nothing arrives
          ((share-v () :b (:minimised :g)) ()
           (share-h () :x (share-v () :b (:minimised :y)) (:minimised :g))))
        for wm = (container-move-wm
                  :source-tree `(share-h () :a ,source :e)
                  :destination-tree '(share-h () :x
                                      (:minimised (share-v () (:minimised :b) (:minimised :y)))
                                      (:minimised :g))
                  :policy :last)
        do (is (equal arrivals (mapcar #'window-proxy (move-container wm))) "~S" source)
           (is (equal destination (cell-proxy-form (destination-cell wm))) "~S" source)
           (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))) "~S" source)))

(test attaching-leaves-the-first-occurrence-minimised
  (let* ((wm (container-move-wm :source-tree '(share-h () (:minimised :a) :e)
                                :destination-tree '(share-h () :x)))
         (seat (current-seat wm))
         (home (current-context wm))
         (destination (destination-context wm))
         (a (first (registered-windows wm :a))))
    (is (equal '(:on) (marks-in-cells wm a :minimised))
        "fixture: a starts minimised in the first context")
    (is (attach-to-context wm seat (list a) destination))
    (is (equal '(:on nil) (marks-in-cells wm a :minimised))
        "the attach changed the first occurrence or copied its mark")
    (warnings-from (lambda () (detach-from-context wm (list a) home)))
    (is (equal '(nil) (marks-in-cells wm a :minimised))
        "detaching the first changed the second")
    (is (member a (tree-windows (cell-tree (destination-cell wm))))
        "the second occurrence disappeared")
    (is (attach-to-context wm seat (list a) home))
    (is (equal '(nil nil) (marks-in-cells wm a :minimised))
        "the re-attached first occurrence is not open")))

(test edit-marks-reaches-a-container
  (let* ((wm (container-move-wm))
         (cell (presented-cell wm))
         (container (moving-container wm)))
    (edit-marks cell container
                (lambda (marks) (with-mark marks :minimised :on)))
    (is-marks '(:minimised :on) (window-marks (cell-tree cell) container))
    (edit-marks cell container
                (lambda (marks) (with-mark marks :minimised nil)))
    (is-marks '() (window-marks (cell-tree cell) container))))

(test the-commanding-seats-history-gains-the-arrivals-at-the-back-recent-first-then-the-never-focused-in-tree-order
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)
                                :source-focus '(:d :a :b) :destination-focus '(:x)))
         (seat (current-seat wm))
         (destination (destination-cell wm)))
    (move-container wm)
    (is (equal '(:x :b :d :c :g) (seat-history-names seat destination)))
    (let ((tail (last (seat-history seat) 4)))
      (is (every (lambda (occurrence) (eq destination (occurrence-cell occurrence))) tail)
          "no source entry comes after the arrivals")
      (is (equal '(:b :d :c :g)
                 (mapcar (lambda (occurrence) (window-proxy (occurrence-window occurrence)))
                         tail))))))

(test a-second-seat-gains-no-destination-occurrence-and-its-source-focus-falls-to-a-window-that-stayed
  (let* ((second-seat (make-seat :two))
         (wm (container-move-wm :destination-tree '(share-h () :x)
                                :seats (list (make-seat :one) second-seat)))
         (source (presented-cell wm)))
    (focus-in-order second-seat source (registered-windows wm :c :a :b))
    (move-container wm)
    (is (null (seat-focus-history second-seat (destination-cell wm))))
    (is (equal '(:a) (seat-history-names second-seat source))
        "c and b moved and a stayed")))

(test the-sources-hint-on-a-moved-window-is-cleared
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (set-hint source (first (registered-windows wm :c)) :bottom)
    (move-container wm)
    (is (null (cell-hint source)))))

(test moving-into-the-trailing-context-adds-a-new-trailing-context
  (let* ((*default-rule* 'share-h)
         (wm (container-move-wm))
         (trailing (trailing-context wm)))
    (setf (context-new-window-policy trailing) :last)
    (move-container wm :destination trailing)
    (is (equal `(share-h () ,*moved-form*) (cell-proxy-form (cell-of wm trailing))))
    (is (= 4 (length (context-sequence wm))))
    (is (not (eq trailing (trailing-context wm))))
    (is (context-blank-p (trailing-context wm)))))

(test a-container-holding-a-window-that-is-not-attachable-is-refused-and-nothing-changes
  (let ((wm (container-move-wm :destination-tree '(share-h () :x) :source-focus '(:a :c)
                               :destination-focus '(:x))))
    (setf (window-closed-p (first (registered-windows wm :c))) t)
    (hint-destination wm :x)
    (let ((before (context-state wm))
          (arrived :unset))
      (is (= 1 (length (warnings-from (lambda () (setf arrived (move-container wm)))))))
      (is (null arrived))
      (is (equal before (context-state wm))))))

(test the-root-a-container-of-another-tree-and-the-source-as-destination-change-nothing
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x (share-v () :y :f))
                                :source-focus '(:a :b) :destination-focus '(:x)))
         (before (progn (hint-destination wm :x)
                        (set-hint (presented-cell wm) (first (registered-windows wm :a)) :bottom)
                        (context-state wm)))
         (foreign (child-item (second (container-children
                                       (cell-tree (destination-cell wm)))))))
    (is (null (move-container wm :container (cell-tree (presented-cell wm)))))
    (is (null (move-container wm :container foreign)))
    (is (null (move-container wm :destination (current-context wm))))
    (is (equal before (context-state wm)))))

;;; A move that unwinds: the WM's minter, passed to MAKE-TEST-WM through
;;; CONTAINER-MOVE-WM, signals. Both seats focus windows of the container in
;;; the source, so the unwind has history to leave valid.

(test a-fault-while-the-destination-tree-is-prepared-changes-neither-tree-nor-any-history
  ;; Building the WM draws 13 ids (the monitor's, three contexts' and the stamped
  ;; roots and containers of their cells, then the pinned context's and its cell's
  ;; root's); the :beside hint on :x makes prepare group :x with the container,
  ;; which draws the 14th. The same move without the hint draws no id, so the
  ;; 14th call is the grouping's; the unchanged state says it came before
  ;; anything was stored.
  (flet ((faulting-wm (hinted)
           (let ((wm (container-move-wm
                      :destination-tree '(share-h () :x :y) :destination-focus '(:x)
                      :source-focus '(:d :a :b) :policy :last
                      :seats (list (make-seat :one) (make-seat :two))
                      :minter (signalling-minter (alphabet-minter) :on 14))))
             (focus-in-order (second (wm-seats wm)) (presented-cell wm)
                             (registered-windows wm :c :a))
             (when hinted
               (hint-destination wm :x))
             wm)))
    (is (null (minter-fault-call-of (lambda () (move-container (faulting-wm nil)))))
        "without the hint the move mints nothing")
    (let* ((wm (faulting-wm t))
           (trees (mapcar #'cell-proxy-form (wm-cells wm)))
           (ids (mapcar (lambda (cell) (tree-container-ids (cell-tree cell)))
                        (wm-cells wm)))
           (histories (seat-histories wm))
           (contexts (context-sequence wm)))
      (is (eql 14 (minter-fault-call-of (lambda () (move-container wm)))))
      (is (equal trees (mapcar #'cell-proxy-form (wm-cells wm))))
      (is (equal ids (mapcar (lambda (cell) (tree-container-ids (cell-tree cell)))
                             (wm-cells wm))))
      (is (equal histories (seat-histories wm)))
      (is (equal contexts (context-sequence wm))))))

(test a-fault-in-the-final-tidy-leaves-the-container-moved-with-its-history-in-arrival-order
  ;; The trailing context is the destination: the tidy that adds the next
  ;; trailing context draws that context's id first, and that is the call that
  ;; faults, the 14th after the build's 13 (the move draws nothing before it:
  ;; its container keeps its ids). The cell's root would be the 15th.
  (let* ((wm (container-move-wm
              :source-focus '(:d :a :b)
              :seats (list (make-seat :one) (make-seat :two))
              :minter (signalling-minter (alphabet-minter) :on 14)))
         (source (presented-cell wm))
         (trailing (trailing-context wm))
         (destination (cell-of wm trailing))
         (moved-ids (tree-container-ids (moving-container wm))))
    (setf (context-new-window-policy trailing) :last)
    (focus-in-order (second (wm-seats wm)) source (registered-windows wm :c :a))
    (let ((contexts (context-sequence wm)))
      (is (eql 14 (minter-fault-call-of
                   (lambda () (move-container wm :destination trailing)))))
      (is (equal contexts (context-sequence wm))
          "the tidy added no context")
      (is (equal `(share-h () ,*moved-form*) (cell-proxy-form destination)))
      (is (equal moved-ids (tree-container-ids
                            (child-item (first (container-children
                                                (cell-tree destination)))))))
      (is (equal '(share-h () :a :e) (cell-proxy-form source)))
      (is (equal '(:b :d :c :g) (seat-history-names (current-seat wm) destination))
          "recent first in the source, then the never-focused in tree order")
      (is (null (stale-history-entries wm)))
      (let ((ids (loop for cell in (wm-cells wm)
                       append (tree-container-ids (cell-tree cell)))))
        (is (= (length ids) (length (remove-duplicates ids :test #'equal)))
            "no id is in two trees"))
      (multiple-value-bind (saved notes problem) (round-trip (state-snapshot wm))
        (declare (ignore saved notes))
        (is (null problem) "the restart codec encodes and decodes the state")))))

;;; The move and carry commands on the selected item (SL-018, DEC-210 to
;;; DEC-216): the outlined container, else the focused window. Each test makes
;;; the selection with select-parent, as a user does, and runs the command
;;; through RUN-COMMAND. The destination, "dest", is the next context; it places
;;; an arrival by :last (CONTAINER-MOVE-WM).

(defun outlined-name-form (wm)
  "The literal, with window names, of the container WM's primary seat has
outlined in its current cell, or NIL when none is."
  (let ((container (selected-container wm)))
    (and container (sublis (mapcar (lambda (window) (cons window (window-proxy window)))
                                   (tree-windows container))
                           (tree-form container)))))

(test move-to-next-context-moves-the-outlined-container-and-the-user-stays-with-no-outline
  (let* ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-tree '(share-h () :x)))
         (home (current-context wm))
         (selection (seat-selection (current-seat wm))))
    (is (null (command-warnings wm #'move-to-next-context)))
    (is (eq selection (seat-selection (current-seat wm))) "the move wrote no selection")
    (is (equal `(share-h () :x ,*moved-form*) (cell-proxy-form (destination-cell wm))))
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))
    (is (eq home (current-context wm)) "the user did not follow the container")
    (is (null (selected-container wm)))))

(test carry-to-next-context-moves-the-outlined-container-and-focuses-the-window-that-was-focused
  (let* ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (is (null (command-warnings wm #'carry-to-next-context)))
    (is (equal `(share-h () :x ,*moved-form*) (cell-proxy-form (destination-cell wm))))
    (is (equal '(share-h () :a :e) (cell-proxy-form source)))
    (is (eq (destination-context wm) (current-context wm)) "the user followed the container")
    (is (eq (first (registered-windows wm :b)) (primary-focus wm)))))

(test after-carry-the-same-container-is-outlined-and-a-second-carry-moves-it-again
  (let* ((*default-rule* 'share-h)
         (wm (outlined-move-wm 1 :source-focus '(:b) :destination-tree '(share-h () :x)))
         (moved-id (container-id (moving-container wm)))
         (trailing (trailing-context wm)))
    (setf (context-new-window-policy trailing) :last)
    (command-warnings wm #'carry-to-next-context)
    (is (equal *moved-form* (outlined-name-form wm)))
    (is (equal moved-id (container-id (selected-container wm))))
    (command-warnings wm #'carry-to-next-context)
    (is (eq trailing (current-context wm)))
    (is (equal `(share-h () ,*moved-form*) (cell-proxy-form (cell-of wm trailing))))
    (is (equal '(share-h () :x) (cell-proxy-form (destination-cell wm))))
    (is (equal *moved-form* (outlined-name-form wm)))))

(test after-carry-of-a-container-that-collapsed-to-an-inner-container-that-container-is-outlined
  ;; the destination holds b and g, so only c and d arrive: the master-stack
  ;; collapses to the share-v that held them
  (let ((wm (outlined-move-wm 2 :source-focus '(:c) :destination-focus '(:x)
                                :destination-tree '(share-h () :x :b :g))))
    (command-warnings wm #'carry-to-next-context)
    (is (equal '(share-h () :x :b :g (share-v () :c :d)) (cell-proxy-form (destination-cell wm))))
    (is (eq (first (registered-windows wm :c)) (primary-focus wm)))
    (is (equal '(share-v () :c :d) (outlined-name-form wm)))))

(test after-carry-of-a-container-that-collapsed-to-one-window-nothing-is-outlined
  ;; only d arrives
  (let ((wm (outlined-move-wm 2 :source-focus '(:d) :destination-focus '(:x)
                                :destination-tree '(share-h () :x :b :c :g))))
    (command-warnings wm #'carry-to-next-context)
    (is (equal '(share-h () :x :b :c :g :d) (cell-proxy-form (destination-cell wm))))
    (is (eq (first (registered-windows wm :d)) (primary-focus wm)))
    (is (null (selected-container wm)))))

(test carry-focuses-an-overlapping-focused-window-where-it-was-and-outlines-nothing
  ;; the destination already tiles b, the focused window; c d g arrive
  (let ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-focus '(:x :b)
                                :destination-tree '(share-h () :x :b))))
    (command-warnings wm #'carry-to-next-context)
    (is (equal `(share-h () :x :b (master-stack (:ratio 3/5) (share-v () :c :d) :g))
               (cell-proxy-form (destination-cell wm))))
    (is (eq (destination-context wm) (current-context wm)))
    (is (eq (first (registered-windows wm :b)) (primary-focus wm)))
    (is (null (selected-container wm)))))

(test carry-when-the-destination-holds-every-window-leaves-it-unchanged-and-focuses-the-window-there
  (let* ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-focus '(:x)
                                 :destination-tree '(share-h () :x :b :c :d :g)))
         (source (presented-cell wm))
         (destination (destination-cell wm)))
    (hint-destination wm :x)
    (command-warnings wm #'carry-to-next-context)
    (is (equal '(share-h () :a :e) (cell-proxy-form source)))
    (is (equal '(share-h () :x :b :c :d :g) (cell-proxy-form destination)))
    (is (equal (list (first (registered-windows wm :x)) :bottom)
               (hint-data (cell-hint destination))))
    (is (eq (destination-context wm) (current-context wm)))
    (is (eq (first (registered-windows wm :b)) (primary-focus wm)))
    (is (null (selected-container wm)))))

(test during-a-pending-switch-a-command-moves-the-previewed-window-only
  (let ((wm (preview-candidate (outlined-move-wm 1 :source-focus '(:a :b)
                                                   :destination-tree '(share-h () :x)))))
    (command-warnings wm #'move-to-next-context)
    (is (equal `(share-h () ,*moved-form* :e) (cell-proxy-form (presented-cell wm))))
    (is (equal '(share-h () :x :a) (cell-proxy-form (destination-cell wm))))))

(test during-a-pending-switch-previewing-the-selections-own-window-a-command-moves-the-outlined-container
  (let ((wm (outlined-move-wm 1 :source-focus '(:a :b) :destination-tree '(share-h () :x))))
    (preview-candidate wm)
    (step-switch (current-seat wm) :previous)
    (command-warnings wm #'move-to-next-context)
    (is (equal '(share-h () :a :e) (cell-proxy-form (presented-cell wm))))
    (is (equal `(share-h () :x ,*moved-form*) (cell-proxy-form (destination-cell wm))))))

(test with-the-root-outlined-move-and-carry-change-nothing-and-do-not-switch
  (let* ((wm (outlined-move-wm 2 :source-focus '(:b) :destination-tree '(share-h () :x)))
         (home (current-context wm))
         (before (context-state wm)))
    (is (null (command-warnings wm #'move-to-next-context)))
    (is (null (command-warnings wm #'carry-to-next-context)))
    (is (equal before (context-state wm)))
    (is (eq home (current-context wm)))))

(test move-to-context-moves-the-focused-window-to-the-context-named-and-the-user-stays
  (let* ((wm (container-move-wm :source-focus '(:a) :destination-tree '(share-h () :x)))
         (home (current-context wm)))
    (is (null (command-warnings wm #'move-to-context 2)))
    (is (equal '(share-h () :x :a) (cell-proxy-form (destination-cell wm))))
    (is (equal `(share-h () ,*moved-form* :e) (cell-proxy-form (presented-cell wm))))
    (is (eq home (current-context wm)) "the user did not follow the window")))

(test move-to-context-with-the-root-outlined-changes-nothing
  (let* ((wm (outlined-move-wm 2 :source-focus '(:b) :destination-tree '(share-h () :x)))
         (before (context-state wm)))
    (is (null (command-warnings wm #'move-to-context 2)))
    (is (equal before (context-state wm)))))

(test a-refused-carry-of-a-window-does-not-switch
  (let ((wm (container-move-wm :source-focus '(:a) :destination-tree '(share-h () :x))))
    (setf (window-closed-p (first (registered-windows wm :a))) t)
    (let ((home (current-context wm))
          (before (context-state wm))
          (selection (seat-selection (current-seat wm))))
      (is (= 1 (length (command-warnings wm #'carry-to-next-context))))
      (is (equal before (context-state wm)))
      (is (eq selection (seat-selection (current-seat wm))))
      (is (eq home (current-context wm))))))

(test a-refused-carry-of-a-container-does-not-switch
  (let ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-tree '(share-h () :x))))
    (setf (window-closed-p (first (registered-windows wm :c))) t)
    (let ((home (current-context wm))
          (before (context-state wm))
          (selection (seat-selection (current-seat wm))))
      (is (= 1 (length (command-warnings wm #'carry-to-next-context))))
      (is (equal before (context-state wm)))
      (is (eq selection (seat-selection (current-seat wm))))
      (is (eq home (current-context wm))))))

(test a-refused-carry-of-a-container-whose-focused-window-the-destination-holds-does-not-switch
  (let ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-focus '(:b)
                                :destination-tree '(share-h () :b))))
    (setf (window-closed-p (first (registered-windows wm :c))) t)
    (let ((home (current-context wm))
          (before (context-state wm))
          (selection (seat-selection (current-seat wm))))
      (is (= 1 (length (command-warnings wm #'carry-to-next-context))))
      (is (equal before (context-state wm)))
      (is (eq selection (seat-selection (current-seat wm))))
      (is (eq home (current-context wm))))))

(test move-and-carry-act-on-the-focused-float
  (flet ((float-wm ()
           (destructuring-bind (a f) (adopted-windows :a :f)
             (let ((wm (make-test-wm :tree (list 'share-h nil a) :floating (floats-in-box f)
                                     :focus (list a f)
                                     :contexts '((:name "dest")))))
               (setf (context-new-window-policy (find-context wm "dest")) :last)
               (register-windows wm a f)))))
    (let* ((wm (float-wm))
           (home (current-context wm)))
      (command-warnings wm #'move-to-next-context)
      (is (equal (list (first (registered-windows wm :f)))
                 (mapcar #'first (floating-form (destination-cell wm)))))
      (is (null (floating-form (presented-cell wm))))
      (is (eq home (current-context wm))))
    (let ((wm (float-wm)))
      (command-warnings wm #'carry-to-next-context)
      (is (equal (list (first (registered-windows wm :f)))
                 (mapcar #'first (floating-form (presented-cell wm)))))
      (is (eq (destination-context wm) (current-context wm)))
      (is (eq (first (registered-windows wm :f)) (primary-focus wm))))))

(test attach-to-next-context-with-a-container-outlined-attaches-every-window-in-it
  (let ((wm (outlined-move-wm 1 :source-focus '(:b) :destination-tree '(share-h () :x))))
    (command-warnings wm #'attach-to-next-context)
    (is (equal '(share-h () :x :b :c :d :g) (cell-proxy-form (destination-cell wm)))
        "every window of the container, in its order")
    (is (equal `(share-h () :a ,*moved-form* :e) (cell-proxy-form (presented-cell wm)))
        "attaching removes nothing from the source")))

;;; A run: the membership operations on several windows at once (IMP-141). The
;;; command resolves a seat's selection to the run's windows; these are those
;;; lists, in order.

(test attaching-a-run-places-it-in-order-after-the-focused-tile
  (destructuring-bind (a b w y) (adopted-windows :a :b :w :y)
    (let ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a))))
      (register-windows wm a b w y)
      (setf (context-new-window-policy (current-context wm)) :after-focused)
      (is (attach-to-context wm (current-seat wm) (list w y) (current-context wm)))
      (is (equal (list 'share-h nil a w y b) (cell-form wm))))))

(test attaching-a-run-to-an-empty-cell-keeps-its-order
  (destructuring-bind (w y) (adopted-windows :w :y)
    (let ((wm (make-test-wm :tree '(share-h ()))))
      (register-windows wm w y)
      (is (attach-to-context wm (current-seat wm) (list w y) (current-context wm)))
      (is (equal (list 'share-h nil w y) (cell-form wm))))))

(test attach-to-next-context-remembers-the-focused-window-of-a-run-first
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (let ((wm (contexts-wm (list a b c))))
      (take-focus (wm-seat wm) c wm)
      (run-command wm #'span-backward)
      (command-warnings wm #'attach-to-next-context)
      (run-command wm #'next-context)
      (is (eq c (primary-focus wm)) "the run is b and c, and c had the focus"))))

(test attaching-a-run-to-the-current-context-focuses-the-most-recent-of-it
  (destructuring-bind (a w y) (adopted-windows :a :w :y)
    (let* ((wm (contexts-wm (list w y) (list :windows (list a) :name "b")))
           (seat (wm-seat wm)))
      (take-focus seat y wm)
      (take-focus seat w wm)
      (run-command wm #'switch-context "b")
      (attach-to-context wm seat (list w y) (current-context wm))
      (is (eq w (primary-focus wm))))))

(test attaching-a-run-places-only-the-windows-the-cell-lacks
  (destructuring-bind (a w y) (adopted-windows :a :w :y)
    (let ((wm (make-test-wm :tree (list 'share-h nil a w) :focus (list a))))
      (register-windows wm a w y)
      (setf (context-new-window-policy (current-context wm)) :after-focused)
      (is (attach-to-context wm (current-seat wm) (list y w) (current-context wm)))
      (is (equal (list 'share-h nil a y w) (cell-form wm))
          "the window the cell holds moved or entered twice"))))

(test attaching-a-run-with-an-unattachable-window-warns-once-and-changes-nothing
  (destructuring-bind (a w gone) (adopted-windows :a :w :gone)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a))))
      (register-windows wm a w gone)
      (setf (window-closed-p gone) t)
      (let ((before (membership-state wm)))
        (is (= 1 (length (warnings-from
                          (lambda () (attach-to-context wm (current-seat wm)
                                                       (list w gone)
                                                       (current-context wm))))))
            "one warning for the run")
        (is (equal before (membership-state wm)))))))

(test detaching-a-run-warns-once-with-how-many-are-now-in-no-context
  (destructuring-bind (a w y) (adopted-windows :a :w :y)
    (let ((wm (make-test-wm :tree (list 'share-h nil a w y) :focus (list a w))))
      (register-windows wm a w y)
      (let ((warnings (warnings-from
                       (lambda () (detach-from-context wm (list w y)
                                                       (current-context wm))))))
        (is (= 1 (length warnings)) "one warning for the run")
        (is (search "2 windows" (first warnings)) "~S" warnings)
        (is (equal (list 'share-h nil a) (cell-form wm)))
        (is (equal (list w y) (orphans wm)))))))

(test toggling-a-mixed-run-floats-the-tiled-windows-only
  (with-zero-style
    (destructuring-bind (a b f) (adopted-windows :a :b :f)
      (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :floating (floats-in-box f)
                               :focus (list a) :area '(0 0 100 100)))
             (cell (presented-cell wm)))
        (register-windows wm a b f)
        (is-true (toggle-floating-in-cell wm (current-seat wm) (list a f)
                                             (cell-of wm)))
        (is (equal (list f a) (mapcar #'car (floating-form cell))))
        (is (equal (list b) (tree-windows (cell-tree cell))))))))

(test toggling-a-run-of-floats-tiles-them-all
  (with-zero-style
    (destructuring-bind (a f g) (adopted-windows :a :f :g)
      (let* ((wm (make-test-wm :tree (list 'share-h nil a) :floating (floats-in-box f g)
                               :focus (list a) :area '(0 0 100 100)))
             (cell (presented-cell wm))
             (context (current-context wm)))
        (register-windows wm a f g)
        (setf (context-new-window-policy context) :last)
        (is-true (toggle-floating-in-cell wm (current-seat wm) (list f g) (cell-of wm context)))
        (is (null (floating-form cell)))
        (is (equal (list a f g) (tree-windows (cell-tree cell))))))))

(test moving-a-run-of-windows-keeps-their-order-and-marks
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (source (presented-cell wm))
         (destination (destination-cell wm)))
    (destructuring-bind (c d) (registered-windows wm :c :d)
      (mark-in-cell source c :maximized :on)
      (mark-in-cell source d :fullscreen :on)
      (is (equal (list c d) (move-items wm (list c d))))
      (is (equal '(:x :c :d)
                 (mapcar #'window-proxy (tree-windows (cell-tree destination)))))
      (is (equal '(:maximized :on) (window-marks (cell-tree destination) c)))
      (is (equal '(:fullscreen :on) (window-marks (cell-tree destination) d)))
      (is (equal '(:a :b :g :e)
                 (mapcar #'window-proxy (tree-windows (cell-tree source))))))))

(test moving-a-window-beside-a-container-keeps-their-order
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (container (moving-container wm))
         (e (first (registered-windows wm :e))))
    (is (equal '(:b :c :d :g :e) (mapcar #'window-proxy (move-items wm (list container e)))))
    (is (equal '(:x :b :c :d :g :e)
               (mapcar #'window-proxy
                       (tree-windows (cell-tree (destination-cell wm))))))
    (is (equal '(:a) (mapcar #'window-proxy
                             (tree-windows (cell-tree (presented-cell wm))))))))

(test moving-a-run-whose-window-the-destination-holds-leaves-that-occurrence-alone
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x :g)
                                :destination-focus '(:x)))
         (destination (destination-cell wm))
         (g (first (registered-windows wm :g))))
    (mark-in-cell destination g :fullscreen :on)
    (destructuring-bind (b) (registered-windows wm :b)
      (is (equal (list b) (move-items wm (list b g))))
      (is (equal '(:x :g :b)
                 (mapcar #'window-proxy (tree-windows (cell-tree destination)))))
      (is (equal '(:fullscreen :on) (window-marks (cell-tree destination) g)))
      (is (equal '(:a :c :d :e)
                 (mapcar #'window-proxy
                         (tree-windows (cell-tree (presented-cell wm)))))))))

(test moving-a-run-with-an-unattachable-window-is-refused-and-nothing-changes
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (destination (destination-cell wm)))
    (hint-destination wm :x)
    (destructuring-bind (c d) (registered-windows wm :c :d)
      (setf (window-closed-p d) t)
      (let ((before (context-state wm))
            (arrived :unset))
        (is (= 1 (length (warnings-from (lambda () (setf arrived (move-items wm (list c d))))))))
        (is (null arrived))
        (is (equal before (context-state wm)))
        (is (equal (list (first (registered-windows wm :x)) :bottom)
                   (hint-data (cell-hint destination))))))))

;;; The context commands take the whole run (IMP-141), not only the window its
;;; anchor stands on. Each test makes the run in the mode, as a user does, and
;;; leaves the mode: the run outlives it.

(defun run-forms (wm &optional (seat (wm-seat wm)))
  "The literal for each item SEAT's run covers in WM's current cell, in sibling
order: a window as its proxy, a container built of its windows' proxies."
  (let* ((cell (presented-cell wm))
         (items (selected-items (seat-selection seat) (cell-tree cell)
                                (seat-focus seat cell) (seat-stored-history seat))))
    (mapcar (lambda (item)
              (if (container-p item)
                  (sublis (mapcar (lambda (window)
                                    (cons window (window-proxy window)))
                                  (item-windows item))
                          (tree-form item))
                  (window-proxy item)))
            items)))

(test attaching-a-run-to-the-next-context-places-it-in-order-after-the-focused-tile
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)
                                :destination-tree '(share-h () :x)
                                :destination-focus '(:x)
                                :policy :after-focused))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a :b) (run-forms wm)) "fixture: a run of two")
    (run-command wm #'leave-keymap)
    (run-command wm #'attach-to-next-context)
    (is (equal '(share-h () :x :a :b) (cell-proxy-form (destination-cell wm)))
        "the run entered together, in its order, after the focused tile")
    (is (equal '(share-h () :a :b :c) (cell-proxy-form source))
        "attaching removed nothing from the source")))

(test move-to-context-moves-the-whole-run-but-not-to-the-context-it-is-in
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)
                                :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (run-command wm #'leave-keymap)
    (let ((before (context-state wm)))
      (is (null (command-warnings wm #'move-to-context 1)))
      (is (equal before (context-state wm)))
      (is (equal '(:a :b) (run-forms wm)) "the run is still selected"))
    (is (null (command-warnings wm #'move-to-context 2)))
    (is (equal '(share-h () :x :a :b) (cell-proxy-form (destination-cell wm))))
    (is (equal '(share-h () :c) (cell-proxy-form source)))))

(test attaching-a-run-to-an-empty-context-keeps-its-order
  (let ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                               :source-focus '(:a)
                               :destination-tree '(share-h ()))))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (run-command wm #'leave-keymap)
    (run-command wm #'attach-to-next-context)
    (is (equal '(share-h () :a :b) (cell-proxy-form (destination-cell wm))))))

(test moving-a-run-to-the-next-context-places-it-in-order-after-the-focused-tile
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)
                                :destination-tree '(share-h () :x)
                                :destination-focus '(:x)
                                :policy :after-focused))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a :b) (run-forms wm)) "fixture: a run of two")
    (run-command wm #'leave-keymap)
    (run-command wm #'move-to-next-context)
    (is (equal '(share-h () :x :a :b) (cell-proxy-form (destination-cell wm)))
        "the run entered together, in its order, after the focused tile")
    (is (equal '(share-h () :c) (cell-proxy-form source))
        "both the run's windows left the source")))

(test moving-a-run-to-an-empty-context-keeps-its-order
  (let ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                               :source-focus '(:a)
                               :destination-tree '(share-h ()))))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (run-command wm #'leave-keymap)
    (run-command wm #'move-to-next-context)
    (is (equal '(share-h () :a :b) (cell-proxy-form (destination-cell wm))))))

(test moving-a-run-that-holds-a-container-keeps-the-containers-arrangement
  (let* ((wm (container-move-wm
              :source-tree '(share-h () :a (master-stack (:ratio 3/5) :b :c) :e)
              :source-focus '(:a)
              :destination-tree '(share-h ())))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a (master-stack (:ratio 3/5) :b :c)) (run-forms wm))
        "fixture: the run holds the container and a window")
    (run-command wm #'leave-keymap)
    (run-command wm #'move-to-next-context)
    (is (equal '(share-h () :a (master-stack (:ratio 3/5) :b :c))
               (cell-proxy-form (destination-cell wm)))
        "the container keeps its rule, its params and its children")
    (is (equal '(share-h () :e) (cell-proxy-form source)))))

(test carrying-a-run-to-the-next-context-keeps-it-selected-there
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)
                                :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (run-command wm #'leave-keymap)
    (run-command wm #'carry-to-next-context)
    (is (eq (destination-context wm) (current-context wm)) "the user followed the run")
    (is (equal '(:a :b) (run-forms wm)) "the run is selected in the destination")
    (is (eq (first (registered-windows wm :a)) (primary-focus wm))
        "and the window focused before is focused again")
    (is (equal '(share-h () :c) (cell-proxy-form source)))))

(test carrying-a-run-grown-backwards-to-the-next-context-keeps-it-selected
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:b)
                                :destination-tree '(share-h () :x)))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-backward)
    (is (= -1 (selection-extent (seat-selection seat) (cell-tree cell)
                                (seat-focus seat cell)
                                (seat-stored-history seat)))
        "fixture: grown backwards from b to a")
    (run-command wm #'leave-keymap)
    (run-command wm #'carry-to-next-context)
    (is (eq (destination-context wm) (current-context wm)) "the user followed the run")
    (is (equal '(:a :b) (run-forms wm)) "the run is selected in the destination")
    (is (eq (first (registered-windows wm :b)) (primary-focus wm))
        "and the window focused before is focused again")))

(test moving-a-run-of-all-the-roots-children-takes-them-all
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b)
                                :source-focus '(:a)
                                :destination-tree '(share-h () :x)))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a :b) (run-forms wm)) "fixture: the run is the whole root")
    (run-command wm #'leave-keymap)
    (run-command wm #'move-to-next-context)
    (is (equal '(share-h () :x :a :b) (cell-proxy-form (destination-cell wm))))
    (is (null (tree-windows (cell-tree source))) "the source holds no window")))

;;; detach-window takes every window selected (IMP-141)

(test detaching-a-run-removes-both-its-windows-and-warns-once
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)))
         (source (presented-cell wm)))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a :b) (run-forms wm)) "fixture: a run of two")
    (run-command wm #'leave-keymap)
    (let ((warnings (warnings-from (lambda () (run-command wm #'detach-window)))))
      (is (= 1 (length warnings)) "one warning for the run")
      (is (search "2 windows" (first warnings)) "~S" warnings))
    (is (equal '(share-h () :c) (cell-proxy-form source)))
    (is (every (lambda (window) (null (window-contexts wm window)))
               (registered-windows wm :a :b))
        "both are now in no context")))

(test detaching-a-container-outlined-removes-every-window-in-it
  (let* ((wm (outlined-move-wm 1 :source-tree '(share-h () :a (share-v () :b :c) :e)
                               :source-focus '(:b)))
         (source (presented-cell wm)))
    (is (equal '(share-v () :b :c) (outlined-name-form wm))
        "fixture: the container is outlined")
    (run-command wm #'detach-window)
    (is (equal '(share-h () :a :e) (cell-proxy-form source)))))

(test detaching-with-the-root-outlined-removes-every-window-in-it
  (let* ((wm (outlined-move-wm 2 :source-tree '(share-h () :a (share-v () :b :c) :e)
                               :source-focus '(:b)))
         (source (presented-cell wm)))
    (run-command wm #'detach-window)
    (is (null (tree-windows (cell-tree source))))))

(test detach-window-with-a-window-named-removes-that-one-despite-a-run
  (let* ((wm (container-move-wm :source-tree '(share-h () :a :b :c)
                                :source-focus '(:a)))
         (source (presented-cell wm))
         (b (first (registered-windows wm :b))))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (equal '(:a :b) (run-forms wm)) "fixture: a run of two")
    (run-command wm #'leave-keymap)
    (run-command wm #'detach-window b)
    (is (equal '(share-h () :a :c) (cell-proxy-form source))
        "the window named alone left")))

(test detach-window-with-a-float-focused-removes-that-float-alone
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a)
                             :floating (floats-in-box f)
                             :focus (list a f)))
           (cell (presented-cell wm)))
      (register-windows wm a f)
      (let ((warnings (warnings-from (lambda () (run-command wm #'detach-window)))))
        (is (= 1 (length warnings)) "one warning for the one window")
        (is (search "1 window" (first warnings)) "~S" warnings))
      (is (null (floating-form cell)) "the float left")
      (is (equal (list a) (tree-windows (cell-tree cell)))
          "the tile behind it stayed"))))

;;; Contexts outside the sequence (SL-029 PHASE-02)
;;;
;;; The WM has one context outside the sequence, its pinned context: a place for
;;; the windows the user pins, which every reader asking "which contexts hold
;;; this window" takes and no reader asking "where can the user step" does. Its
;;; place in no sequence is what its NIL ordinal and NIL name record. These tests
;;; build their WMs with MAKE-PINNED-WM (t/fixtures/wm.lisp). A refusal is a
;;; warning of type REFUSAL, so WARNINGS-FROM and COMMAND-WARNINGS count them.

(test a-new-wm-has-a-pinned-context-outside-the-sequence
  (let* ((wm (make-pinned-wm))
         (pinned (pinned-context wm))
         (sequence (orrery.wm::wm-contexts wm)))
    (is (not (null pinned)) "the WM has no pinned context")
    (is (eq :pinned (context-role pinned)))
    (is (null (orrery.wm::context-ordinal pinned)) "the pinned context has an ordinal")
    (is (null (context-name pinned)) "the pinned context has a name")
    (is (equal (list pinned) (wm-overlays wm))
        "the overlays are not exactly the pinned context")
    (is (not (member pinned sequence)) "the pinned context is in the sequence")
    (is (equal (append sequence (list pinned)) (all-contexts wm))
        "all-contexts is not the sequence and then the overlays")
    (is (eq :sequence (context-role (first sequence))))))

;;; The restore builds its own pinned context, after the saved ones: t/restore
;;; comes later in this system, so the two pieces of a restore that matter here
;;; (a saved state and a window river announced with its identifier) are built
;;; where they are read.

(test a-restore-leaves-a-fresh-empty-pinned-context-outside-the-restored-sequence
  (with-manage-config
    (let* ((minter (alphabet-minter))
           (saved (saved-state-of :contexts (list (context-literal))
                                  :windows (list (window-literal))
                                  :focus '(("k3m9q2x" . "a1b2c3d4e5f6"))))
           (wm (make-test-wm :minter minter))
           (before (pinned-context wm)))
      (register-windows wm (identified-window (funcall minter) :adopted-p nil
                                                            :identifier "a1b2c3d4e5f6"))
      (let ((built (build-restore wm saved)))
        (requests-sent *manage-requests* (lambda () (install-restore wm built)))
        (let ((pinned (pinned-context wm)))
          (is (not (null pinned)) "the restored WM has no pinned context")
          (is (not (eq before pinned)) "the restore kept the construction's pinned context")
          (is (eq :pinned (context-role pinned)))
          (is (not (member pinned (context-sequence wm)))
              "the restored WM's sequence holds the pinned context")
          (is (equal (list pinned) (wm-overlays wm))
              "the restore left the overlays not exactly the pinned context")
          (is (equal '("k3m9q2x") (context-ids wm))
              "the restore added a context to the restored sequence")
          (is (null (cell-windows (cell-of wm pinned)))
              "the restored pinned cell is not empty")
          (is (not (member (orrery.wm::context-id pinned) (context-ids wm)
                           :test #'equal))
              "the pinned context was given a restored context's id"))))))

(test a-position-names-a-context-of-the-sequence-and-never-the-pinned-one
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (sequence (context-sequence wm)))
    (dotimes (index (length sequence))
      (is (eq (nth index sequence) (find-context wm (1+ index)))))
    (is (null (find-context wm (1+ (length sequence))))
        "a position past the sequence named a context")
    (is (null (find-context wm 0)))))

(test identity-id-and-cell-lookups-answer-the-pinned-context
  (let* ((wm (make-pinned-wm))
         (pinned (pinned-context wm))
         (cell (pinned-cell wm))
         (window (pinned-window wm)))
    (is (not (null window)) "fixture: the pinned cell holds no window")
    (is (eq pinned (find-context wm pinned)) "the pinned context's own identity names nothing")
    (is (eq pinned (context-by-id wm (orrery.wm::context-id pinned))))
    (is (eq pinned (cell-context wm cell)) "the pinned cell names no context")
    (is (equal (list cell) (window-cells wm window)))
    (is (equal (list pinned) (window-contexts wm window)))))

(test the-sequence-readers-never-include-the-pinned-context
  ;; home holds a window, so switching away from it does not collect it.
  (let* ((wm (make-pinned-wm :tree '(share-h () a) :focus '(a)
                             :contexts '((:name "web"))))
         (pinned (pinned-context wm))
         (home (first (orrery.wm::wm-contexts wm)))
         (web (find-context wm "web")))
    (is (not (member pinned (context-sequence wm))))
    (is (eq home (current-context wm)))
    (switch-to-context wm web)
    (is (eq web (current-context wm)))
    ;; Visited, so a reader over every context would answer it.
    (setf (orrery.wm::context-visited-p pinned) t)
    (is (eq home (last-visited-context wm))
        "the last-visited context is not the one before it in the sequence")
    (is (not (eq pinned (last-visited-context wm))))))

(test a-new-contexts-ordinal-follows-the-sequences-highest-not-the-pinned-nil
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (highest (reduce #'max (context-sequence wm)
                          :key #'orrery.wm::context-ordinal))
         (new (add-context wm (make-cell :minter (wm-minter wm)))))
    (is (= (1+ highest) (orrery.wm::context-ordinal new))
        "a context outside the sequence moved the next ordinal")))

(test a-new-context-shows-its-floats
  (let* ((wm (make-pinned-wm))
         (context (add-context wm)))
    (is (context-floats-shown-p context) "an added context hides its floats")
    (is (context-floats-shown-p (ensure-pad "notes" wm))
        "a pad hides its floats")
    (is (context-floats-shown-p (pinned-context wm))
        "the pinned context hides its floats")))

(test the-contexts-query-has-no-entry-for-the-pinned-context
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (pinned (pinned-context wm))
         (items (run-command wm #'orrery.commands::contexts)))
    (is (equal (context-ids wm) (mapcar (lambda (item) (getf item :id)) items))
        "the contexts query is not the sequence")
    (is (not (member (orrery.wm::context-id pinned)
                     (mapcar (lambda (item) (getf item :id)) items)
                     :test #'equal))
        "the contexts query listed the pinned context")))

(test a-context-switch-and-a-tidy-leave-the-pinned-context-where-it-is
  ;; The pinned context is blank, no name and no window: the sequence rules
  ;; would collect it if the tidy read it.
  (let* ((wm (make-pinned-wm :tree '(share-h () a) :focus '(a) :pinned '()
                             :contexts '((:tree (share-v () b) :focus (b) :name "web"))))
         (pinned (pinned-context wm))
         (web (find-context wm "web"))
         (tree (cell-tree-form (pinned-cell wm)))
         (floats (floating-form (pinned-cell wm))))
    (switch-to-context wm web)
    (tidy-contexts wm)
    (tidy-contexts wm)
    (is (eq pinned (pinned-context wm)) "the switch replaced the pinned context")
    (is (equal (list pinned) (wm-overlays wm)) "the switch changed the overlays")
    (is (not (member pinned (context-sequence wm))))
    (is (equal tree (cell-tree-form (pinned-cell wm))) "the tidy wrote the pinned tree")
    (is (equal floats (floating-form (pinned-cell wm))) "the tidy wrote the pinned floats")))

(test a-swap-in-the-sequence-leaves-the-pinned-context-where-it-is
  (let* ((wm (make-pinned-wm :tree '(share-h () a) :focus '(a)
                             :contexts '((:name "web"))))
         (pinned (pinned-context wm))
         (floats (floating-form (pinned-cell wm)))
         (before (context-sequence wm)))
    (is (null (command-warnings wm #'swap-context-next)))
    (is (not (equal before (context-sequence wm))) "fixture: the swap changed the sequence")
    (is (eq pinned (pinned-context wm)) "the swap replaced the pinned context")
    (is (equal (list pinned) (wm-overlays wm)) "the swap changed the overlays")
    (is (not (member pinned (context-sequence wm))))
    (is (equal floats (floating-form (pinned-cell wm))) "the swap wrote the pinned floats")))

(test a-closed-pinned-window-leaves-the-pinned-cell-and-every-seats-history
  (let* ((window (proxied-window :pinned-node))
         (wm (make-pinned-wm :seats (list (make-seat :one) (make-seat :two))
                             :pinned (floats-in-box window)
                             :pinned-focus (list window)))
         (cell (pinned-cell wm))
         (other (second (wm-seats wm))))
    (setf (seat-focus other cell) window)
    (is (equal (list window) (seat-focus-history (first (wm-seats wm)) cell))
        "fixture: the first seat did not focus it in the pinned cell")
    (is (equal (list window) (seat-focus-history other cell))
        "fixture: the second seat did not focus it in the pinned cell")
    (report-closed-through-river wm window)
    (reap-sent wm)
    (is (null (cell-windows cell)) "the closed window stayed in the pinned cell")
    (is (not (member window (wm-windows wm))) "the closed window stayed in the WM")
    (dolist (seat (wm-seats wm))
      (is (null (seat-focus-history seat cell))
          "a seat still remembers the closed pinned window"))))

(test a-pinned-window-is-not-an-orphan-and-the-windows-query-names-its-context
  (let* ((wm (make-pinned-wm))
         (pinned (pinned-context wm))
         (window (pinned-window wm))
         (items (run-command wm #'orrery.commands::windows))
         (item (find (window-id window) items
                     :key (lambda (item) (getf item :id)) :test #'equal)))
    (is (not (null item)) "the windows query does not list the pinned window")
    (is (equal (list (orrery.wm::context-id pinned)) (getf item :contexts))
        "the windows query does not name the pinned context")
    (is (not (member window (orphans wm))) "the pinned window is an orphan")))

(test attaching-a-window-to-the-pinned-context-is-refused-and-changes-nothing
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pinned-wm))
           (pinned (pinned-context wm)))
      (register-also wm a)
      (let ((before (context-state wm)))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda ()
                             (attach-to-context wm (current-seat wm) (list a) pinned)))
          (is (= 1 (length warnings)) "attaching a window to the pinned context did not refuse")
          (is (search "sequence" (or (first warnings) "")) "~S" warnings)
          (is (null outcome) "a refusal answers nil"))
        (is (equal before (context-state wm)))
        (let ((warnings (command-warnings wm #'attach-window a pinned)))
          (is (= 1 (length warnings)) "the attach-window command did not refuse")
          (is (search "sequence" (or (first warnings) "")) "~S" warnings))
        (is (equal before (context-state wm)))))))

(test tiling-a-float-in-the-pinned-context-is-refused-and-changes-nothing
  (let* ((wm (make-pinned-wm))
         (pinned (pinned-context wm))
         (cell (pinned-cell wm))
         (window (pinned-window wm))
         (box (floating-box cell window))
         (before (context-state wm)))
    (is-true box "fixture: the pinned window has no float box")
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda ()
                         (toggle-floating-in-cell wm (current-seat wm)
                                                     (list window) (cell-of wm pinned))))
      (is (= 1 (length warnings)) "tiling a float in the pinned context did not refuse")
      (is (search "sequence" (or (first warnings) "")) "~S" warnings)
      (is (null outcome) "a refusal answers nil"))
    (is (equalp box (floating-box cell window))
        "the refusal lost the pinned window's float box")
    (is (equal before (context-state wm)))))

(test floating-a-tile-in-the-pinned-context-is-allowed
  ;; A tree in a context outside the sequence stays possible (DEC-257). The tile
  ;; is the one a restore leaves there, so nothing places it in this test
  ;; (checkpoint 3, RV-142 F-18).
  (multiple-value-bind (wm windows report) (restored-pinned-tile-wm)
    (declare (ignore report))
    (destructuring-bind (base tile) windows
      (declare (ignore base))
      (let* ((pinned (pinned-context wm))
             (cell (pinned-cell wm))
             (seat (current-seat wm)))
        (orrery.wm::remember-box tile (apply #'rect *float-box*))
        (is (member tile (tree-windows (cell-tree cell)))
            "fixture: the pinned cell tiles it")
        (is (toggle-floating-in-cell wm seat (list tile) (cell-of wm pinned))
            "floating a tile in the pinned context was refused")
        (is (find tile (mapcar #'child-item (cell-floating cell)))
            "it did not end floating")
        (is (not (member tile (tree-windows (cell-tree cell))))
            "it stayed tiled")))))

(test moving-a-tile-to-the-pinned-context-is-refused-and-leaves-it-in-the-source
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)))
           (pinned (pinned-context wm))
           (home (current-context wm)))
      (register-also wm a)
      (let ((before (context-state wm)))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda ()
                             (move-window-to-cell wm (current-seat wm) a
                                                  (cell-of wm pinned) (cell-of wm home))))
          (is (= 1 (length warnings)) "moving a tile to the pinned context did not refuse")
          (is (search "sequence" (or (first warnings) "")) "~S" warnings)
          (is (null outcome) "a refusal answers nil"))
        (is (equal before (context-state wm)))
        (is (member a (tree-windows (cell-tree (presented-cell wm))))
            "the refusal detached the tile from the source")))))

(test a-float-moves-to-the-pinned-context-and-reports-moved
  (let* ((f (boxed-window :f))
         (wm (make-pinned-wm :floating (floats-in-box f)))
         (pinned (pinned-context wm))
         (home (current-context wm)))
    (register-also wm f)
    (is (member f (cell-windows (presented-cell wm)))
        "fixture: the float is not in the current cell")
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda () (move-window-to-cell wm (current-seat wm) f
                                                       (cell-of wm pinned) (cell-of wm home))))
      (is (null warnings) "~S" warnings)
      (is (eq :moved outcome)))
    (is (find f (mapcar #'child-item (cell-floating (pinned-cell wm))))
        "the float did not arrive floating in the pinned context")
    (is (not (member f (cell-windows (presented-cell wm)))) "the float stayed in the source")))

(test moving-a-container-to-the-pinned-context-is-refused-and-changes-nothing
  (let* ((wm (container-move-wm :destination-tree '(share-h () :x)))
         (pinned (pinned-context wm))
         (container (moving-container wm))
         (before (context-state wm)))
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda ()
                         (move-items-to-cell wm (current-seat wm) (list container)
                                                (cell-of wm pinned) (cell-of wm))))
      (is (= 1 (length warnings)) "moving a container to the pinned context did not refuse")
      (is (search "sequence" (or (first warnings) "")) "~S" warnings)
      (is (null outcome)))
    (is (equal before (context-state wm)))))

(test the-context-commands-refuse-the-pinned-context-and-change-nothing
  (let* ((wm (make-pinned-wm :tree '(share-h () a) :focus '(a)
                             :contexts '((:name "web"))))
         (pinned (pinned-context wm))
         (before (context-state wm)))
    (dolist (call (list (lambda () (command-warnings wm #'switch-context pinned))
                        (lambda () (command-warnings wm #'rename-context "renamed" pinned))
                        (lambda () (command-warnings wm #'close-context pinned))))
      (let ((warnings (funcall call)))
        (is (= 1 (length warnings)) "the command did not refuse the pinned context")
        (is (search "sequence" (or (first warnings) "")) "~S" warnings))
      (is (equal before (context-state wm))))))

(test the-wm-sequence-operations-signal-on-the-pinned-context-and-change-nothing
  (let* ((wm (make-pinned-wm :tree '(share-h () a) :focus '(a)
                             :contexts '((:name "web"))))
         (pinned (pinned-context wm))
         (home (current-context wm))
         (before (context-state wm)))
    (dolist (call (list (lambda () (orrery.wm::enter-context wm pinned))
                        (lambda () (switch-to-context wm pinned))
                        (lambda () (swap-contexts wm pinned home))
                        (lambda () (swap-contexts wm home pinned))
                        (lambda () (remove-context wm pinned))))
      (signals error (funcall call))
      (is (equal before (context-state wm))))))

(test a-window-the-pinned-and-a-sequence-context-hold-is-focused-where-it-is-shown
  ;; SL-029 PHASE-10 (design § Reaching the pinned tier): a window a shown cell
  ;; shows is focused where it is, so this one takes the keyboard in the pinned
  ;; cell and the current context stays current
  (let* ((a (boxed-window :a))
         (wm (make-pinned-wm :tree '(share-h ())
                             :contexts (list (list :tree (list 'share-h nil a)
                                                   :focus (list a) :name "web"))
                             :pinned (floats-in-box a)))
         (pinned (pinned-context wm))
         (web (find-context wm "web"))
         (home (current-context wm)))
    (register-also wm a)
    (is (eq home (current-context wm)))
    (is (equal (list web pinned) (window-contexts wm a))
        "fixture: the window is not in the pinned context and one of the sequence")
    (let ((warnings (warnings-from (lambda () (run-command wm #'focus-window a)))))
      (is (null warnings) "~S" warnings))
    (is (eq home (current-context wm)) "the focus changed the current context")
    (is (eq a (primary-focus wm)))
    (multiple-value-bind (window cell) (keyboard-focus (current-seat wm) wm)
      (is (eq a window))
      (is (eq (cell-of wm pinned) cell)
          "the keyboard is not in the cell that shows the window"))))

(test no-command-errors-on-the-pinned-context-or-a-pinned-window
  (destructuring-bind (a b) (adopted-windows :a :b)
    (destructuring-bind (k) (windows-of-app "kitty" :k)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :pinned (floats-in-box k)))
             (pinned (pinned-context wm))
             (home (current-context wm))
             (seat (current-seat wm)))
        (register-also wm a b)
        (place-in-cell wm seat (list b) (cell-of wm pinned))
        (is (eq pinned (context-by-id wm (orrery.wm::context-id pinned)))
            "the socket cannot resolve (:id <pinned id>) to the pinned context")
        (flet ((runs (command &rest arguments)
                 (finishes (warnings-from
                            (lambda () (apply #'run-command wm command arguments))))))
          (runs #'switch-context pinned)
          (runs #'rename-context "renamed" pinned)
          (runs #'close-context pinned)
          (runs #'attach-window a pinned)
          (runs #'move-window a pinned home)
          (runs #'move-window b home pinned)
          (runs #'focus-window k)
          (finishes (warnings-from (lambda () (raise-or-run-spawns wm "kitty"))))
          (runs #'detach-window k pinned))))))

;;; RV-135 F-3 (SL-029 PHASE-11): MOVE-ITEMS-TO-CELL stores the destination's
;;; tree, and remembers the arrivals there, before it forgets the source's
;;; occurrences, so a pending switch keeps a candidate that is one of the moved
;;; windows: the window is shown in the destination when the switch drops an
;;; occurrence only if no shown cell holds its window. The state is built with
;;; the primitive and START-SWITCHING, since a switch over a context the display
;;; does not show is one no command starts (SWITCH-WINDOW offers only what a
;;; shown cell holds, and switching context ends a pending switch).

(test a-move-between-contexts-keeps-a-pending-switch-previewing-a-moved-window
  (destructuring-bind (a w1 w2 b) (adopted-windows :a :w1 :w2 :b)
    (let* ((wm (register-also
                (make-pinned-wm
                 :tree (list 'share-h nil a (list 'share-v nil w1 w2))
                 :focus (list w1 w2)
                 :contexts (list (list :tree (list 'share-h nil b) :name "b"))
                 :pinned nil
                 :area '(0 0 100 100))
                a w1 w2 b))
           (seat (current-seat wm))
           (source (current-context wm))
           (source-cell (presented-cell wm))
           (destination (find-context wm "b"))
           (container (child-item (second (container-children (cell-tree source-cell))))))
      (is (eq w2 (seat-focus seat source-cell wm))
          "fixture: the seat did not focus w2 last in the source")
      (run-command wm #'switch-context "b")
      (is (eq destination (current-context wm))
          "fixture: the destination is not current")
      (start-switching seat source-cell)
      (is (equal (list w2 w1) (mapcar #'occurrence-window (switch-offered-occurrences seat)))
          "fixture: the switch does not offer the source's two windows")
      (is (eq w1 (candidate-window seat)) "fixture: the candidate is not the older w1")
      (is (null (showing-cell w1 wm))
          "fixture: a shown cell holds the candidate before the move")
      (is (equal (list w1 w2)
                 (run-command wm #'move-items-to-cell wm seat (list container)
                              (cell-of wm destination) (cell-of wm source)))
          "fixture: the move did not carry both windows")
      (is (equal '(share-h () :b (share-v () :w1 :w2))
                 (cell-proxy-form (cell-of wm destination)))
          "fixture: the container did not arrive whole in the destination")
      (is-true (seat-switch seat) "the move dropped the pending switch")
      (is (eq w1 (candidate-window seat))
          "the switch's candidate is no longer the moved window")
      (is (eq (cell-of wm destination) (showing-cell w1 wm))
          "the candidate does not resolve in the destination that shows it")
      (is (member w1 (switch-offerings seat))
          "the switch dropped the moved window: ~S"
          (mapcar #'window-proxy (switch-offerings seat))))))

;;; Minimising and the keyboard (SL-036 PHASE-07). Two seats in every row.

(defun stored-places (wm)
  "The place each seat of WM last took the focus in, as SEATED-WM names it."
  (loop for seat in (wm-seats wm)
        collect (find (seat-stored-cell seat) '(:base :pins :pad)
                      :key (lambda (place) (place-cell wm place)))))

(test minimising-gives-each-seat-its-next-open-window
  (let ((wm (seated-wm '(((:base :a :b :c)) ((:base :b :a :c))))))
    (minimise-in wm :base :c)
    (is (equal '(:b :a) (keyboards wm)))
    (is (equal '(nil nil :on)
               (loop for name in '(:a :b :c)
                     collect (first (marks-in-cells wm (called wm name) :minimised))))
        "only c carries the mark")
    (minimise-in wm :base :b :a)
    (is (equal '(nil nil) (keyboards wm)) "nothing open, no focus")
    (is (equal '(:base :base) (stored-places wm)))
    (is (equal '(:on :on :on)
               (loop for name in '(:a :b :c)
                     collect (first (marks-in-cells wm (called wm name) :minimised))))
        "no window is restored to fill the gap")))

(test minimising-writes-the-mark-and-nothing-else
  ;; a window, a container and a float, whose box is kept
  (let* ((wm (seated-wm '(((:base :a :b :f)) ((:base :f :b :a)))
                        :tree '(share-h () (:a 2) ((share-v () (:b 3) :c) 5)) :floats '(:f)))
         (cell (presented-cell wm))
         (before (proxy-form wm)))
    (flet ((kept ()
             (append (mapcar #'seat-stored-history (wm-seats wm))
                     (mapcar #'child-box (cell-floating cell))))
           (items ()
             (list (called wm :a) (called wm :f) (second (tree-containers (cell-tree cell))))))
      (let ((kept (kept)))
        (dolist (index '(0 1 2))
          (minimise-item wm cell (nth index (items))))
        (is (equal '(share-h () ((:minimised :a) 2)
                     ((:minimised (share-v () (:b 3) :c)) 5))
                   (proxy-form wm)))
        (is-true (minimised-p (first (cell-floating cell))))
        (is (every #'eq kept (kept)) "a stored history or a box was written"))
      (dolist (index '(0 1 2))
        (edit-marks cell (nth index (items)) (constantly '())))
      (is (equal before (proxy-form wm))))))

(test a-minimised-groups-caption-is-the-window-last-used-in-it
  (let* ((wm (seated-wm '(((:base :b :c :a))) :tree '(share-h () :a (tabbed () :b :c))))
         (cell (presented-cell wm))
         (group (second (tree-containers (cell-tree cell)))))
    (minimise-item wm cell group)
    (arranged wm)
    (is (eq (called wm :c) (orrery.model::bar-caption-window group (cell-plan cell))))))

(test a-minimised-group-moved-away-keeps-the-order-its-windows-were-used-in
  (let* ((wm (seated-wm '(((:base :b :c :a)) ((:base :a)))
                        :tree '(share-h () :a (tabbed () :b :c))))
         (seat (first (wm-seats wm)))
         (home (current-context wm))
         (away (trailing-context wm))
         (group (second (tree-containers (cell-tree (presented-cell wm))))))
    (minimise-item wm (presented-cell wm) group)
    (move-items-to-cell wm seat (list group) (cell-of wm away) (cell-of wm home))
    (is (equal '(:c :b) (mapcar #'window-proxy
                                (history-windows (seat-stored-history seat)
                                                 (cell-of wm away)))))
    (switch-to-context wm away)
    (is (equal '(:c nil) (keyboards wm)))))

;;; Restoring (SL-036 PHASE-09)

(defparameter *nested-minimised*
  '(share-h () :a (:minimised (share-v () (:minimised :b)
                                (:minimised (tabbed () (:minimised :c) (:minimised :d))))))
  "c and d two minimised containers deep, each minimised itself.")

(test restoring-an-item-opens-its-containers-and-leaves-its-siblings
  ;; an item is a window's name, or a container's place in TREE-CONTAINERS
  (loop for (item expected) in
        '((:b (share-h () :a (share-v () :b #1=(:minimised (tabbed () . #2=((:minimised :c)
                                                                         (:minimised :d)))))))
          (:c (share-h () :a (share-v () (:minimised :b) (tabbed () :c (:minimised :d)))))
          (1 (share-h () :a (share-v () (:minimised :b) #1#)))
          (2 (share-h () :a (share-v () (:minimised :b) (tabbed () . #2#))))
          (0 #3=(share-h () :a (:minimised (share-v () (:minimised :b) #1#))))
          (:a #3#))
        for wm = (seated-wm '(((:base :a))) :tree *nested-minimised* :pads '(:b :c))
        for cell = (presented-cell wm)
        do (minimise-in wm :pad :b :c)
           (mark-in-cell cell (called wm :c) :maximized :on)
           (restore-item cell (if (keywordp item)
                                  (called wm item)
                                  (nth item (tree-containers (cell-tree cell))))
                         wm)
           (is (equal expected (proxy-form wm)) "~S" item)
           (is (eq :on (getf (child-marks (tree-child (cell-tree cell) (called wm :c)))
                             :maximized))
               "~S: a zoom mark went" item)
           (is (equal '(:b :c) (mapcar #'window-proxy
                                       (cell-suppressed-windows (place-cell wm :pad))))
               "~S: opened in the pad too" item)))

(test restoring-a-float-opens-it-alone-and-shows-no-hidden-layer
  (let* ((wm (seated-wm '(((:base :a))) :floats '(:f :g)))
         (cell (presented-cell wm)))
    (minimise-in wm :base :f :g)
    (setf (tier-shown-p :floats wm) nil)
    (restore-item cell (called wm :f) wm)
    (is (equal '(:g) (mapcar #'window-proxy (cell-suppressed-windows cell))))
    (is-false (tier-shown-p :floats wm))))

(test restoring-a-window-in-a-floating-container-opens-the-float-and-what-holds-it
  (let ((cell (cell-with-floats
               '(share-h () a)
               `(((share-h () b (:minimised (share-v () (:minimised c) d)))
                  ,*float-box* (:minimised :on))))))
    (restore-item cell 'c (make-test-wm))
    (is (equal '(((share-h () b (share-v () c d)))) (floating-form cell)))))

(test restoring-what-is-open-writes-nothing
  (let* ((wm (seated-wm '(((:base :a))) :floats '(:f)))
         (cell (presented-cell wm))
         (stored (list (cell-tree cell) (cell-floating cell))))
    (dolist (name '(:a :f)) (restore-item cell (called wm name) wm))
    (is (every #'eq stored (list (cell-tree cell) (cell-floating cell))))))

(test entering-a-context-raises-an-open-window
  (let* ((wm (seated-wm '(((:base :a :b :c)) ((:base :b :a :c)))))
         (home (current-context wm)))
    (switch-to-context wm (trailing-context wm))
    (is (equal '(nil nil) (keyboards wm)) "fixture: a blank context")
    (mark-in-cell (cell-of wm home) (called wm :c) :minimised :on)
    (switch-to-context wm home)
    (is (equal '(:b :a) (keyboards wm)))
    (is (equal '(:b :a)
               (loop for seat in (wm-seats wm)
                     collect (window-proxy (occurrence-window
                                            (first (seat-stored-history seat))))))
        "a minimised window was raised")))

(test minimising-leaves-a-pending-switchs-entries
  ;; the container minimised holds c, the first seat's focus, and b, the second
  ;; seat's candidate
  (let* ((wm (seated-wm '(((:base :a :b :d :c)) ((:base :c :d :b :a)))
                        :tree '(share-h () :a (share-v () :b :c) :d)))
         (cell (presented-cell wm)))
    (flet ((offered ()
             (loop for seat in (wm-seats wm)
                   collect (mapcar #'window-proxy (switch-offerings seat)))))
      (dolist (seat (wm-seats wm)) (start-switching seat cell))
      (is (equal '(:d :b) (keyboards wm)) "fixture: the previews")
      (is (equal '((:c :d :b :a) (:a :b :d :c)) (offered)) "fixture: the offerings")
      (minimise-item wm cell (second (tree-containers (cell-tree cell))))
      (is (equal '((:c :d :b :a) (:a :b :d :c)) (offered))
          "minimising took windows from a pending switch")
      (is (equal '(:d :b)
                 (loop for seat in (wm-seats wm)
                       collect (window-proxy (candidate-window seat))))
          "a candidate was dropped")
      (minimise-in wm :base :d :a)
      (is-true (every #'seat-switch (wm-seats wm))
               "minimising the rest ended a pending switch"))))

(test minimising-leaves-a-switch-the-window-another-cell-shows-open
  (let ((wm (seated-wm '(((:base :a) (:pins :b) (:base :c)) ((:pins :b) (:base :a)))
                       :pins '(:b))))
    (dolist (seat (wm-seats wm))
      (setf (seat-gesture seat) (start-switch (switch-occurrences seat wm))))
    (is (equal '(:b :b) (keyboards wm)) "fixture: both preview the pinned b")
    (minimise-in wm :base :b)
    (is (equal '(:b :b) (keyboards wm)))))

;;; SL-041 PHASE-05 (VT-2)

(test a-step-on-a-closed-window-is-unresolved
  (let* ((wm (seated-wm '(((:base :a :b)))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b)))
    (start-stepping seat base b)
    (let ((step (seat-pending seat)))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "fixture: b does not resolve in the base")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: b does not resolve in the base"))
      (setf (window-closed-p b) t)
      (reap-sent wm)
      (is (null (orrery.wm::pending-candidate seat wm))
          "the closed window still resolves")
      (is (eq step (seat-pending seat))
          "closing the window ended the step"))))

(test a-container-step-follows-its-next-open-window
  ;; w comes first in tree order and z is more recent: the history chooses z
  (let* ((wm (seated-wm '(((:base :a :w :z :y)))
                        :tree '(share-h () :a (tabbed () :w :y :z))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container (group-of wm :y))
         (y (called wm :y))
         (z (called wm :z)))
    (start-stepping seat base container)
    (let ((step (seat-pending seat)))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq y (and candidate (occurrence-window candidate)))
            "fixture: the container's most recent window is not the candidate")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: the candidate is not in the base"))
      (setf (window-closed-p y) t)
      (reap-sent wm)
      (is (eq step (seat-pending seat)) "closing the candidate ended the step")
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq z (and candidate (occurrence-window candidate)))
            "the container did not move to its next open window")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "the next open window is not in the base"))
      (let ((*wm* wm))
        (leave-mode seat :commit t))
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq z window) "release did not commit z")
        (is (eq base cell) "release did not commit z in the base"))
      (is (equal (occurrence base z) (first (seat-stored-history seat)))
          "the stored history did not raise the committed window first"))))

(test a-step-ends-when-its-window-changes-cell
  (let* ((wm (seated-wm '(((:base :a :b))) :tree '(share-h () :a :b)
                                               :pads '(:b)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b)))
    (setf (tier-shown-p :pad wm) nil)
    (is-false (tier-shown-p :pad wm) "fixture: the pad is not hidden")
    (start-stepping seat base b)
    (let ((stored (seat-stored-history seat)))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "fixture: b does not resolve in the base")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: b does not resolve in the base"))
      (setf (tier-shown-p :pad wm) t)
      (is (null (seat-pending seat)) "showing the pad did not end the step")
      (is (eq '*root-keymap* (seat-keymap seat))
          "the ended step left the seat in its mode")
      (is (eq stored (seat-stored-history seat))
          "the ended step committed its history")))
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (make-pad-wm
                :tree (list 'share-h nil a b)
                :focus (list a b)
                :contexts (list (list :name "other"))
                :pads nil :pinned nil
                :area '(0 0 800 600)))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (stored (seat-stored-history seat)))
      (start-stepping seat base b)
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "fixture: b does not resolve in the base")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: b does not resolve in the base"))
      (switch-to-context wm (find-context wm "other"))
      (is (null (seat-pending seat)) "a context switch did not end the step")
      (is (eq '*root-keymap* (seat-keymap seat))
          "the ended step left the seat in its mode")
      (is (eq stored (seat-stored-history seat))
          "a context switch committed the step"))))

(test a-step-in-a-shown-pad-ends-when-the-pad-is-hidden
  (let* ((wm (seated-wm '(((:base :a))) :tree '(share-h () :a)
                        :pads '(:b)))
         (seat (wm-seat wm))
         (pad (place-cell wm :pad))
         (b (called wm :b))
         (stored (seat-stored-history seat)))
    (is-true (tier-shown-p :pad wm) "fixture: the pad is not shown")
    (start-stepping seat pad b)
    (let ((candidate (orrery.wm::pending-candidate seat wm)))
      (is (eq b (and candidate (occurrence-window candidate)))
          "fixture: b does not resolve in the pad")
      (is (eq pad (and candidate (occurrence-cell candidate)))
          "fixture: b does not resolve in the pad"))
    (setf (tier-shown-p :pad wm) nil)
    (is-false (tier-shown-p :pad wm) "fixture: the pad is not hidden")
    (is (null (seat-pending seat)) "hiding the pad did not end the step")
    (is (eq '*root-keymap* (seat-keymap seat))
        "the ended step left the seat in its mode")
    (is (eq stored (seat-stored-history seat))
        "the ended step committed its history")))

(test a-minimised-step-candidate-stays
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :a :b :c)))
                          :tree '(share-h () :a :b :c)))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (b (called wm :b)))
      (start-stepping seat base b)
      (let ((step (seat-pending seat)))
        (let ((candidate (orrery.wm::pending-candidate seat wm)))
          (is (eq b (and candidate (occurrence-window candidate)))
              "fixture: b does not resolve in the base")
          (is (eq base (and candidate (occurrence-cell candidate)))
              "fixture: b does not resolve in the base"))
        (minimise-in wm :base :b)
        (is (eq step (seat-pending seat)) "minimising b ended the step")
        (let ((candidate (orrery.wm::pending-candidate seat wm)))
          (is (eq b (and candidate (occurrence-window candidate)))
              "the minimised candidate no longer resolves")
          (is (eq base (and candidate (occurrence-cell candidate)))
              "the minimised candidate is not in the base"))
        (arranged wm)
        (is (placement-visible-p (plan-placement (cell-plan base) b))
            "the minimised candidate is not placed")))
    (let* ((wm (seated-wm '(((:base :a :x :y)))
                          :tree '(share-h () :a (share-v () :x :y))))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (container (group-of wm :x))
           (y (called wm :y)))
      (start-stepping seat base container)
      (let ((step (seat-pending seat)))
        (let ((candidate (orrery.wm::pending-candidate seat wm)))
          (is (eq y (and candidate (occurrence-window candidate)))
              "fixture: the container's window does not resolve")
          (is (eq base (and candidate (occurrence-cell candidate)))
              "fixture: the container's window does not resolve in the base"))
        (minimise-item wm base container)
        (is (eq step (seat-pending seat))
            "minimising the container ended the step")
        (let ((candidate (orrery.wm::pending-candidate seat wm)))
          (is (eq y (and candidate (occurrence-window candidate)))
              "minimising the container changed its candidate")
          (is (eq base (and candidate (occurrence-cell candidate)))
              "the container's candidate is not in the base"))
        (arranged wm)
        (is (placement-visible-p (plan-placement (cell-plan base) y))
            "the minimised container's candidate is not placed")))))

(test a-step-on-a-dissolved-container-is-unresolved
  (let* ((wm (seated-wm '(((:base :a :x :y)))
                        :tree '(share-h () :a (share-v () :x :y))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container (group-of wm :x))
         (container-id (container-id container))
         (x (called wm :x))
         (y (called wm :y)))
    (start-stepping seat base container)
    (let ((step (seat-pending seat)))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq y (and candidate (occurrence-window candidate)))
            "fixture: the container's window does not resolve")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: the container's window does not resolve in the base"))
      (setf (window-closed-p x) t)
      (reap-sent wm)
      (is (null (find-container (cell-tree base) container-id))
          "fixture: the container did not dissolve")
      (is (null (orrery.wm::pending-candidate seat wm))
          "a dissolved container still resolves")
      (is (eq step (seat-pending seat))
          "dissolving the container ended the step"))))

(test a-container-steps-window-change-across-a-display-write-ends-it
  (let* ((wm (seated-wm '(((:base :a :z :y)))
                        :tree '(share-h () :a (share-v () :y :z))
                        :pads '(:y)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container (group-of wm :y))
         (y (called wm :y)))
    (setf (tier-shown-p :pad wm) nil)
    (start-stepping seat base container)
    (let ((stored (seat-stored-history seat)))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq y (and candidate (occurrence-window candidate)))
            "fixture: the container's most recent window is not the candidate")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "fixture: the candidate is not in the base"))
      (setf (tier-shown-p :pad wm) t)
      (is (null (seat-pending seat))
          "showing the pad did not end the container's step")
      (is (eq '*root-keymap* (seat-keymap seat))
          "the ended step left the seat in its mode")
      (is (eq stored (seat-stored-history seat))
          "the ended step committed its history"))))

(test other-windows-leave-a-steps-candidate
  (let* ((wm (seated-wm '(((:base :a :b :c)))
                        :tree '(share-h () :a :b :c)
                        :pins '(:d)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b))
         (c (called wm :c))
         (d (called wm :d)))
    (start-stepping seat base b)
    (let ((step (seat-pending seat)))
      (flet ((candidate-stays (note)
               (let ((candidate (orrery.wm::pending-candidate seat wm)))
                 (is (eq b (and candidate (occurrence-window candidate)))
                     "~A: the candidate is not b" note)
                 (is (eq base (and candidate (occurrence-cell candidate)))
                     "~A: b is not in the base" note))
               (is (eq step (seat-pending seat))
                   "~A: the step is no longer pending" note)))
        (candidate-stays "fixture")
        (is (eq :moved (move-window-to-cell wm seat d (cell-of wm)
                                              (pinned-cell wm)))
            "fixture: d did not open in the base")
        (candidate-stays "opening d")
        (setf (window-closed-p c) t)
        (reap-sent wm)
        (candidate-stays "closing c")
        (minimise-in wm :base :a)
        (candidate-stays "minimising a")))))

(test an-unresolved-step-stays-across-a-display-change
  (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)
                                               :pins '(:b) :pads '(:c)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b)))
    (start-stepping seat base b)
    (let ((step (seat-pending seat)))
      (is-true step "fixture: no step is pending")
      (is (null (orrery.wm::pending-candidate seat wm))
          "fixture: the covered window resolves")
      (is-true (tier-shown-p :pad wm) "fixture: the pad is not shown")
      (setf (tier-shown-p :pad wm) nil)
      (is-false (tier-shown-p :pad wm) "fixture: the pad is not hidden")
      (is (null (orrery.wm::pending-candidate seat wm))
          "hiding the pad uncovered the window")
      (is (eq step (seat-pending seat))
          "hiding the pad ended the unresolved step")
      (setf (tier-shown-p :pad wm) t)
      (is-true (tier-shown-p :pad wm) "fixture: the pad is not shown again")
      (is (null (orrery.wm::pending-candidate seat wm))
          "showing the pad uncovered the window")
      (is (eq step (seat-pending seat))
          "showing the pad ended the unresolved step"))))

(test minimising-a-container-steps-window-moves-it-to-the-next
  ;; a container stop's window is one of its windows not minimised in its own
  ;; right (design § A stop's window), derived at every read
  (let* ((wm (seated-wm '(((:base :a :z :y)))
                        :tree '(share-h () :a (share-v () :y :w :z))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (step nil))
    (start-stepping seat base (group-of wm :y))
    (setf step (seat-pending seat))
    (is (equal (occurrence base (called wm :y)) (pending-candidate seat wm))
        "fixture: the container's most recent window is not the candidate")
    (minimise-in wm :base :y)
    (is (equal (occurrence base (called wm :z)) (pending-candidate seat wm))
        "the container's candidate did not move to its next most recent open window")
    (is (eq step (seat-pending seat)) "minimising the container's window ended the step")
    (is (equal '(:on) (marks-in-cells wm (called wm :y) :minimised))
        "the step changed the minimised window's mark")))

(test minimising-the-last-open-window-of-an-overlay-returns-the-keyboard
  (dolist (place '(:pins :pad))
    ;; the second seat never focused p there
    (let ((wm (seated-wm `(((:base :b :a) (,place :p :q)) ((:base :c) (,place :q)))
                         (if (eq place :pins) :pins :pads) '(:p :q))))
      (is (equal '(:q :q) (keyboards wm)) "fixture: the keyboards are in ~S" place)
      (minimise-in wm place :q)
      (is (equal '(:p :c) (keyboards wm)) "~S: the next open window, or the base" place)
      (is (equal (list place nil) (stored-places wm)))
      (minimise-in wm place :p)
      (is (equal '(:a :c) (keyboards wm)))
      (is (equal '(nil nil) (stored-places wm)) "~S keeps a seat" place))))

(test a-window-pinned-later-does-not-take-the-keyboard
  (dolist (place '(:pins :pad))
    (let ((wm (seated-wm `(((:base :a) (,place :p)) ((:base :b) (,place :p)))
                         (if (eq place :pins) :pins :pads) '(:p)
                         :floats '(:f))))
      (minimise-in wm place :p)
      (dolist (seat (wm-seats wm))
        (remember-window seat (place-cell wm place) (called wm :f)))
      (move-window-to-cell wm (first (wm-seats wm)) (called wm :f)
                              (cell-of wm (cell-context wm (place-cell wm place))) (cell-of wm))
      (is-true (cell-holds-window-p (place-cell wm place) (called wm :f))
               "fixture: f arrived")
      (is (equal '(:a :b) (keyboards wm)) "~S took a keyboard" place))))

(test a-write-to-the-display-returns-the-keyboard-from-an-overlay-with-nothing-open
  (dolist (place '(:pins :pad))
    (let ((wm (seated-wm `(((:base :a) (,place :p :q)) ((:base :b) (,place :q :p)))
                         (if (eq place :pins) :pins :pads) '(:p :q))))
      (flet ((places-after-a-write ()
               (orrery.wm::with-departures (wm))
               (stored-places wm)))
        (mark-minimised wm place :p)
        (is (equal (list place place) (places-after-a-write)))
        (mark-minimised wm place :q)
        (is (equal '(nil nil) (places-after-a-write)))))))

(test closing-the-last-open-window-of-an-overlay-returns-the-keyboard
  (let ((wm (seated-wm '(((:base :a) (:pins :p :q)) ((:base :b) (:pins :p :q)))
                       :pins '(:p :q))))
    (minimise-in wm :pins :p)
    (is (equal '(:q :q) (keyboards wm)) "fixture")
    (detach-from-context wm (list (called wm :q)) (pinned-context wm))
    (is (equal '(:a :b) (keyboards wm)))
    (is (equal '(nil nil) (stored-places wm)))))

(test an-arrival-never-lands-in-a-minimised-container
  ;; a is the first seat's most recent open tile; the second remembers none
  (loop for (policy first second)
          in '((:after-focused (:a :n 1) (:a 1 :n))
               (:first-in-focused (:n :a 1) (:n :a 1))
               (:first (:n :a 1) (:n :a 1))
               (:last (:a 1 :n) (:a 1 :n)))
        do (loop for index below 2
                 for expected in (list first second)
                 do (let* ((wm (seated-wm '(((:base :a :c :b)) ((:base :c :b)))
                                          :tree '(share-h () :a (share-v () :b :c))
                                          :pins '(:n)))
                           (cell (presented-cell wm))
                           (seat (nth index (wm-seats wm))))
                      (set-hint cell (called wm :b) :bottom)
                      (minimise-item wm cell (second (tree-containers (cell-tree cell))))
                      (setf (context-new-window-policy (current-context wm)) policy)
                      (attach-to-context wm seat (list (called wm :n)) (current-context wm))
                      (is (equal `(share-h () ,@(substitute '(:minimised (share-v () :b :c))
                                                            1 expected))
                                 (proxy-form wm))
                          "~S, seat ~D" policy index)))))

(test a-hint-lapses-once-its-target-has-been-minimised
  ;; b is open and in focus again when n arrives
  (dolist (container-p '(nil t))
    (let* ((wm (seated-wm '(((:base :a :b))) :tree '(share-h () :a (share-v () :b :c))
                                             :pins '(:n)))
           (cell (presented-cell wm))
           (b (called wm :b))
           (item (if container-p (tree-container-of (cell-tree cell) b) b))
           (*new-window-policy* :after-focused))
      (set-hint cell b :right)
      (minimise-item wm cell item)
      (restore-item cell item wm)
      (setf (seat-focus (wm-seat wm) cell) b)
      (attach-to-context wm (wm-seat wm) (list (called wm :n)) (current-context wm))
      (is (equal '(share-h () :a (share-v () :b :n :c)) (proxy-form wm))
          "the container: ~S" container-p))))

(test an-arrival-finds-a-context-with-nothing-open
  (let* ((wm (seated-wm '(((:base :a :b)) ((:base :b :a))) :tree '(share-h () :a :b)
                        :pins '(:n)))
         (seat (second (wm-seats wm))))
    (minimise-in wm :base :a :b)
    (attach-to-context wm seat (list (called wm :n)) (current-context wm))
    (is (equal '(share-h () (:minimised :a) (:minimised :b) :n) (proxy-form wm)))))

;;; Extension attributes: a context holding any is occupied (DEC-414)

(defun attribute-patch-of-keys (count)
  "A patch setting COUNT distinct keys, each to a short value."
  (loop for index below count
        collect (cons (format nil "key~D" index) "v")))

(defun wm-with-uncollected-blank ()
  "A WM whose sequence is a blank current trailing context and, before it, a
noncurrent blank that no tidy has collected yet; return the WM, the stale one and
the current one. Built by attributing the first context, leaving it, and
clearing the record directly, so only a tidy run later would collect it."
  (let* ((wm (make-test-wm))
         (stale (current-context wm)))
    (merge-context-attributes wm stale '(("k" . "v")))
    (switch-to-context wm (trailing-context wm))
    (setf (context-extension-record stale) nil)
    (values wm stale (current-context wm))))

(test attributes-make-a-trailing-context-occupied
  (let* ((wm (make-test-wm))
         (attributed (trailing-context wm))
         (id (context-id attributed)))
    (is (eq t (merge-context-attributes wm attributed '(("k" . "v")))))
    (is (equal '(("k" . "v")) (context-extension-record attributed)))
    (is (not (context-blank-p attributed)))
    (is (= id (context-id attributed)) "the attributed context kept its id")
    (is (= 2 (length (context-sequence wm))))
    (let ((fresh (trailing-context wm)))
      (is (not (eq attributed fresh)))
      (is (context-blank-p fresh) "a fresh blank trails the sequence")
      (is (not (equal id (context-id fresh))) "the new trailing context has a fresh id"))
    (switch-to-context wm (trailing-context wm))
    (is (member attributed (context-sequence wm)) "attributed context survives a switch away")
    (swap-contexts wm attributed (trailing-context wm))
    (is (member attributed (context-sequence wm)) "attributed context survives a reorder")
    (is (context-blank-p (trailing-context wm)) "the sequence still ends blank")))

(test clearing-context-attributes-applies-blank-rules
  (let* ((wm (make-test-wm))
         (attributed (current-context wm)))
    (merge-context-attributes wm attributed '(("k" . "v")))
    (is (eq t (merge-context-attributes wm attributed '(("k" . nil)))))
    (is (null (context-extension-record attributed)))
    (is (member attributed (context-sequence wm)) "the current context stays when blank")
    (is (eq attributed (current-context wm)))
    (switch-to-context wm (trailing-context wm))
    (is (null (member attributed (context-sequence wm)))
        "once blank and noncurrent it is collected"))
  (let* ((wm (make-test-wm))
         (attributed (current-context wm)))
    (merge-context-attributes wm attributed '(("k" . "v")))
    (switch-to-context wm (trailing-context wm))
    (is (member attributed (context-sequence wm)))
    (merge-context-attributes wm attributed '(("k" . nil)))
    (is (null (member attributed (context-sequence wm)))
        "clearing a noncurrent, non-last context collects it"))
  ;; contexts with other content keep their lifetime
  (let* ((wm (make-pinned-wm :tree '(share-h () a b)
                             :contexts '((:name "web") (:tree (share-v () c d)))))
         (windowed (current-context wm))
         (named (find-context wm "web"))
         (pad (ensure-pad "notes" wm))
         (pinned (pinned-context wm)))
    (dolist (context (list windowed named pad pinned))
      (merge-context-attributes wm context '(("k" . "v")))
      (is (equal '(("k" . "v")) (context-extension-record context)))
      (merge-context-attributes wm context '(("k" . nil)))
      (is (null (context-extension-record context))))
    (switch-to-context wm (trailing-context wm))
    (is (member windowed (context-sequence wm)) "window-holding context kept")
    (is (member named (context-sequence wm)) "named context kept")
    (is (member pad (wm-overlays wm)) "pad kept")
    (is (member pinned (wm-overlays wm)) "pinned context kept")))

(test attributed-contexts-can-be-explicitly-closed
  (let* ((wm (make-test-wm))
         (attributed (current-context wm)))
    (merge-context-attributes wm attributed '(("k" . "v")))
    (switch-to-context wm (trailing-context wm))
    (multiple-value-bind (warnings result)
        (warnings-from (lambda () (remove-context wm attributed)))
      (declare (ignore result))
      (is (null warnings) "closing an attributed context was refused"))
    (is (null (member attributed (context-sequence wm))))
    (is (= 1 (length (context-sequence wm))))))

(test context-attribute-writes-refuse-without-tidy
  (multiple-value-bind (wm stale current) (wm-with-uncollected-blank)
    (is (= 2 (length (context-sequence wm))) "fixture: an uncollected blank")
    ;; a refused write leaves the record and the sequence alone
    (dolist (patch (list '((1 . "x")) (attribute-patch-of-keys 33) '(("k" . 1))))
      (multiple-value-bind (warnings result)
          (warnings-from (lambda () (merge-context-attributes wm current patch)))
        (is (= 1 (length warnings)) "patch ~S" patch)
        (is (null result)))
      (is (null (context-extension-record current)))
      (is (= 2 (length (context-sequence wm))) "no tidy ran")
      (is (member stale (context-sequence wm))))
    ;; an unchanged record is accepted, writes nothing and runs no tidy
    (is (eq t (merge-context-attributes wm current '())))
    (is (eq t (merge-context-attributes wm current '(("k" . nil)))))
    (is (null (context-extension-record current)))
    (is (member stale (context-sequence wm)))
    ;; a changing write does tidy
    (merge-context-attributes wm current '(("k" . "v")))
    (is (null (member stale (context-sequence wm))))
    ;; and an equal write then keeps the very record
    (let ((record (context-extension-record current)))
      (is (eq t (merge-context-attributes wm current '(("k" . "v")))))
      (is (eq record (context-extension-record current)) "equal write kept the record"))))

;;; Switching across displays: the context goes to a display that holds none

(defun displays-wm (count &rest arguments)
  "A WM as MAKE-TEST-WM builds it from ARGUMENTS, on COUNT connected displays DP-1, DP-2 and
so on, side by side, DP-1 focused, its current context named \"here\", with further ones
named \"web\" and \"other\"."
  (let ((wm (apply #'make-test-wm
                   :outputs (loop for i below count
                                  collect (list (format nil "DP-~D" (1+ i))
                                                (list (* 100 i) 0 100 100)))
                   :contexts '((:name "web") (:name "other"))
                   arguments)))
    (name-context wm (current-context wm) "here")
    wm))

(defun hold (wm context &rest connectors)
  "Make the monitors of WM on CONNECTORS hold CONTEXT, a designator, or nothing when NIL."
  (dolist (connector connectors)
    (setf (monitor-held-context (monitor-on wm connector))
          (and context (find-context wm context)))))

(defun last-used-on (wm context connector)
  "Say that CONTEXT, a designator of one of WM's, was last used on CONNECTOR."
  (setf (orrery.wm::context-last-monitor (find-context wm context)) (monitor-on wm connector)))

(test switching-focuses-the-first-display-that-follows
  ;; (LABEL COUNT &key HELD LAST UNPLUGGED ORDER CALLER EXPECT): from DP-1, to "web", with
  ;; HELD the displays that hold "other", LAST web's last-monitor, ORDER the order of use
  ;; and CALLER the monitor the caller names.
  (loop for (label count . row)
          in '((:last-follows 2 :last "DP-2" :expect "DP-2")
               (:never-used 2 :expect "DP-1")
               (:last-held 2 :last "DP-2" :held ("DP-2") :expect "DP-1")
               (:last-unplugged 2 :last "DP-2" :unplugged "DP-2" :expect "DP-1")
               (:focused-held 2 :held ("DP-1") :expect "DP-2")
               (:last-held-focused-held 3 :last "DP-2" :held ("DP-1" "DP-2") :expect "DP-3")
               (:then-used-last 3 :last "DP-1" :held ("DP-1") :order ("DP-1" "DP-3" "DP-2")
                :expect "DP-3")
               (:last-unplugged-used-last 3 :last "DP-2" :unplugged "DP-2" :held ("DP-1")
                :expect "DP-3")
               (:caller 3 :last "DP-2" :caller "DP-3" :expect "DP-3")
               (:never-used-most-recent 3 :held ("DP-1") :order ("DP-1" "DP-3" "DP-2")
                :expect "DP-3")
               (:caller-held 3 :last "DP-2" :caller "DP-3" :held ("DP-3") :expect "DP-2")
               (:caller-focused 3 :last "DP-2" :caller "DP-1" :expect "DP-1"))
        do (destructuring-bind (&key held last unplugged order caller expect) row
             (let* ((wm (displays-wm count))
                    (seat (first (wm-seats wm)))
                    (web (find-context wm "web")))
               (apply #'hold wm "other" held)
               (when last (last-used-on wm web last))
               (when unplugged
                 (setf (monitor-output (monitor-on wm unplugged)) nil))
               (when order
                 (setf (wm-monitors wm)
                       (mapcar (lambda (connector) (monitor-on wm connector)) order)))
               (is-true (switch-to-context wm web :monitor (and caller (monitor-on wm caller)))
                        "~A" label)
               (is (eq (monitor-on wm expect) (focused-monitor wm)) "~A" label)
               (is (eq web (current-context wm)) "~A" label)
               (is (eq (cell-of wm web expect) (active-cell seat wm)) "~A" label)))))

(defun switch-readings (wm seat)
  "What a switch may write, of WM and SEAT, comparable with EQUAL."
  (list (recent-contexts wm)
        (mapcar #'orrery.wm::context-visited-p (context-sequence wm))
        (mapcar #'orrery.wm::context-last-monitor (context-sequence wm))
        (copy-list (wm-monitors wm))
        (seat-stored-history seat)
        (seat-stored-cell seat)
        (seat-pending seat)))

(test switching-is-refused-with-every-display-held-and-changes-nothing
  (with-test-root ((test-keymap))
    (dolist (asked '("web" 1))
      (multiple-value-bind (wm seat near far a b) (two-display-wm
                                                   :contexts '((:name "web") (:name "other")))
        (hold wm "other" "DP-1" "DP-2")
        (focus-in-order seat far (list b) wm)
        (focus-in-order seat near (list a) wm)
        (switch-over-history wm seat)
        (is-true (seat-pending seat) "fixture: a switch is pending")
        (let* ((before (switch-readings wm seat))
               (answer t)
               (warnings (warnings-from
                          (lambda ()
                            (setf answer (switch-to-context wm (find-context wm asked)))))))
          (is (null answer) "~S" asked)
          (is (= 1 (length warnings)) "~S" asked)
          (is (search "All outputs held" (first warnings)) "~S: ~S" asked warnings)
          (is (equal before (switch-readings wm seat)) "~S changed something" asked))))))

(test switching-is-not-refused-while-the-focused-display-or-another-follows
  (loop for (held expect) in '((("DP-1") "DP-2") (("DP-2" "DP-3") "DP-1"))
        do (let ((wm (displays-wm 3)))
             (apply #'hold wm "other" held)
             (is (null (warnings-from
                        (lambda () (switch-to-context wm (find-context wm "web")))))
                 "~S" held)
             (is (eq (monitor-on wm expect) (focused-monitor wm)) "~S" held))))

(test a-wm-with-no-connected-monitor-refuses-only-when-the-focused-one-is-held
  (let* ((wm (make-test-wm :contexts '((:name "web") (:name "other"))))
         (monitor (focused-monitor wm))
         (web (find-context wm "web")))
    (setf (monitor-held-context monitor) (find-context wm "other"))
    (is (= 1 (length (warnings-from (lambda () (switch-to-context wm web))))))
    (is (eq (find-context wm "other") (current-context wm)))
    (setf (monitor-held-context monitor) nil)
    (switch-to-context wm web)
    (is (eq web (current-context wm)))))

(test asking-a-held-display-for-the-shared-context-moves-the-focus-only
  (let* ((wm (displays-wm 2))
         (seat (first (wm-seats wm)))
         (shared (shared-context wm)))
    (hold wm "other" "DP-1")
    (let ((web (find-context wm "web"))
          (other (find-context wm "other"))
          (sequence (context-sequence wm))
          (visited (mapcar #'orrery.wm::context-visited-p (context-sequence wm))))
      (switch-to-context wm shared)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
      (is (eq (cell-of wm shared "DP-2") (active-cell seat wm)))
      (is (eq shared (shared-context wm)))
      (is (equal (list shared web other (trailing-context wm)) (recent-contexts wm)))
      (is (equal sequence (context-sequence wm)))
      (is (equal visited (mapcar #'orrery.wm::context-visited-p (context-sequence wm)))))))

(defun pin-keyboard-wm (held)
  "A TWO-MONITOR-WM whose keyboard is on the pin of DP-1, with \"web\" last used on DP-2 and
DP-1 holding \"other\" when HELD: (values WM SEAT PINS)."
  (let ((wm (displays-wm 2)))
    (let ((pin (identified-window "p"))
          (seat (first (wm-seats wm)))
          (pins (cell-of wm (pinned-context wm) "DP-1")))
      (register-windows wm pin)
      (add-floats pins (floats-in-box pin))
      (focus-in-order seat pins (list pin) wm)
      (when held (hold wm "other" "DP-1"))
      (last-used-on wm "web" "DP-2")
      (values wm seat pins))))

(test the-keyboard-stays-on-a-pin-of-a-focused-display-that-follows
  (multiple-value-bind (wm seat pins) (pin-keyboard-wm nil)
    (switch-to-context wm (find-context wm "web"))
    (is (eq (monitor-on wm "DP-1") (focused-monitor wm)))
    (is (eq pins (active-cell seat wm)))))

(test a-caller-that-names-a-display-takes-the-keyboard-off-a-pin
  (multiple-value-bind (wm seat pins) (pin-keyboard-wm nil)
    (declare (ignore pins))
    (let ((web (find-context wm "web")))
      (switch-to-context wm web :monitor (monitor-on wm "DP-2"))
      (is (eq (cell-of wm web "DP-2") (active-cell seat wm))))))

(test switching-to-the-shared-context-on-the-focused-display-does-nothing
  (with-test-root ((test-keymap))
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (focus-in-order seat far (list b) wm)
      (focus-in-order seat near (list a) wm)
      (switch-over-history wm seat)
      (is-true (seat-pending seat) "fixture: a switch is pending")
      (let ((before (switch-readings wm seat)))
        (is-true (switch-to-context wm (shared-context wm)))
        (is (equal before (switch-readings wm seat)))))))

(test the-keyboard-leaves-a-pin-of-a-held-display-for-one-that-follows
  (multiple-value-bind (wm seat pins) (pin-keyboard-wm t)
    (declare (ignore pins))
    (let ((web (find-context wm "web")))
      (switch-to-context wm web)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
      (is (eq (cell-of wm web "DP-2") (active-cell seat wm))))))

(test switching-lands-on-the-contexts-window-not-a-pin-used-there-more-recently
  (let* ((wm (displays-wm 2))
         (seat (first (wm-seats wm)))
         (web (find-context wm "web"))
         (far (cell-of wm web "DP-2"))
         (pins (cell-of wm (pinned-context wm) "DP-2")))
    (destructuring-bind (w p x) (adopted-windows :w :p :x)
      (register-windows wm w p x)
      (tile-last far w)
      (tile-last (cell-of wm (current-context wm) "DP-1") x)
      (add-floats pins (floats-in-box p))
      (focus-in-order seat far (list w))
      (focus-in-order seat pins (list p))
      (focus-in-order seat (cell-of wm (current-context wm) "DP-1") (list x) wm)
      (last-used-on wm web "DP-2")
      (switch-to-context wm web)
      (is (equal (list w far) (multiple-value-list (keyboard-focus seat wm)))))))

(test switching-to-a-blank-context-focuses-the-target-with-no-window
  (let* ((wm (displays-wm 2))
         (seat (first (wm-seats wm)))
         (blank (trailing-context wm)))
    (hold wm "other" "DP-1")
    (switch-to-context wm blank)
    (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
    (is (null (keyboard-focus seat wm)))
    (is (eq (cell-of wm blank "DP-2") (seat-stored-cell seat)))))

;;; The order of the contexts on a held display

(test a-held-display-lists-its-context-first-and-last-context-goes-to-the-shared-one
  (let* ((wm (displays-wm 2))
         (seat (first (wm-seats wm)))
         (shared (shared-context wm))
         (web (find-context wm "web"))
         (other (find-context wm "other")))
    (switch-to-context wm web)
    (switch-to-context wm shared)
    (hold wm "other" "DP-2")
    (focus-monitor seat (monitor-on wm "DP-2") wm)
    (is (eq shared (shared-context wm)) "focusing a held display raised its context")
    (is (equal (list other shared web) (subseq (recent-contexts wm) 0 3)))
    (let ((items (served-items wm "contexts")))
      (flet ((rank (context)
               (item-field (find (context-id context) items
                                 :key (lambda (item) (item-field item "id")))
                           "recency")))
        (is (= 1 (rank other)))
        (is (= 2 (rank shared)))))
    (run-command wm #'last-context)
    (is (eq shared (current-context wm)))
    (is (eq (monitor-on wm "DP-1") (focused-monitor wm)))))

;;; Blank contexts that are shared or held, and removing them

(test a-blank-shared-context-survives-while-the-user-is-on-a-held-display
  (let* ((wm (two-monitor-wm :contexts '((:name "web") (:name "other"))))
         (shared (shared-context wm)))
    (hold wm "other" "DP-2")
    (use-monitor wm (monitor-on wm "DP-2"))
    (tidy-contexts wm)
    (is (eq shared (find-context wm shared)))
    (switch-to-context wm (find-context wm "web"))
    (is (null (find-context wm shared)) "no longer shared, and blank")))

(test a-blank-held-context-is-kept-until-released
  (let* ((wm (displays-wm 2))
         (held (add-context wm)))
    (add-context wm)
    (setf (monitor-held-context (monitor-on wm "DP-2")) held)
    (setf (monitor-output (monitor-on wm "DP-2")) nil)
    (tidy-contexts wm)
    (is (eq held (find-context wm held)) "an unplugged display holds it")
    (hold wm nil "DP-2")
    (tidy-contexts wm)
    (is (null (find-context wm held)))))

(test removing-a-held-context-releases-every-display-that-holds-it
  (let* ((wm (displays-wm 3))
         (web (find-context wm "web")))
    (hold wm "web" "DP-2" "DP-3")
    (remove-context wm web)
    (is (every (lambda (monitor) (null (monitor-held-context monitor))) (wm-monitors wm)))))

(test removing-a-shown-context-settles-the-seat-where-it-is
  ;; (HELD SHOWN NEXT WINDOW): DP-1 holds HELD, or follows, SHOWN is removed, and the seat
  ;; goes to WINDOW in NEXT, which DP-1 shows then.
  (with-test-root ((test-keymap))
    (loop for (held shown next window) in '((nil "here" "web" :c) ("other" "other" "here" :a))
          do (multiple-value-bind (wm seat near far a b)
                 (two-display-wm :contexts '((:name "web") (:name "other")))
               (name-context wm (current-context wm) "here")
               (let ((c (first (adopted-windows :c))))
                 (register-windows wm a b c)
                 (tile-last (cell-of wm next "DP-1") c)
                 (focus-in-order seat (cell-of wm next "DP-1") (list c))
                 (focus-in-order seat far (list b) wm)
                 (focus-in-order seat near (list a) wm)
                 (hold wm held "DP-1")
                 (switch-over-history wm seat)
                 (is-true (seat-pending seat) "~S: fixture: a switch is pending" shown)
                 (warnings-from (lambda () (remove-context wm (find-context wm shown))))
                 (is (null (seat-pending seat)) "~S: the switch is still pending" shown)
                 (is (eq (monitor-on wm "DP-1") (focused-monitor wm)) "~S" shown)
                 (is (equal (list (if (eq window :a) a c) (cell-of wm next "DP-1"))
                            (multiple-value-list (keyboard-focus seat wm)))
                     "~S" shown))))))

(test a-context-shown-after-a-removal-was-last-used-on-the-focused-display
  ;; The keyboard stays on a pin, so no seat writes the order.
  (with-test-root ((test-keymap))
    (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
      (declare (ignore near far))
      (let ((pin (first (adopted-windows :p)))
            (pins (cell-of wm (pinned-context wm) "DP-1"))
            (web (find-context wm "web")))
        (register-windows wm a b pin)
        (add-floats pins (floats-in-box pin))
        (setf (seat-focus seat pins wm) pin)
        (last-used-on wm web "DP-2")
        (warnings-from (lambda () (remove-context wm (current-context wm))))
        (is (eq web (current-context wm)) "fixture: web is not shown next")
        (orrery.wm::forget-active-cell seat (constantly t))
        (switch-to-context wm web)
        (is (eq (monitor-on wm "DP-1") (focused-monitor wm)))))))

(test removing-a-context-no-display-shows-leaves-a-pending-switch-alone
  (with-test-root ((test-keymap))
    (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
      (focus-in-order seat far (list b) wm)
      (focus-in-order seat near (list a) wm)
      (switch-over-history wm seat)
      (is-true (seat-pending seat) "fixture: no switch is pending")
      (remove-context wm (find-context wm "web"))
      (is-true (seat-pending seat)))))

(test removing-the-shared-context-from-a-held-display-marks-the-next-visited
  (let* ((wm (displays-wm 2))
         (seat (first (wm-seats wm)))
         (shared (shared-context wm))
         (next (find-context wm "web")))
    (hold wm "other" "DP-2")
    (focus-monitor seat (monitor-on wm "DP-2") wm)
    (is-false (orrery.wm::context-visited-p next) "fixture")
    (remove-context wm shared)
    (is (eq next (shared-context wm)))
    (is-true (orrery.wm::context-visited-p next))
    (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
    (is (eq (cell-of wm (find-context wm "other") "DP-2") (active-cell seat wm)))))

;;; A jump to a window

(defun jump-wm ()
  "A three-display WM whose context \"web\" tiles :w on DP-2 only and was last used on
DP-3: (values WM SEAT WEB W)."
  (let* ((wm (displays-wm 3))
         (web (find-context wm "web"))
         (w (first (adopted-windows :w))))
    (register-windows wm w)
    (tile-last (cell-of wm web "DP-2") w)
    (last-used-on wm web "DP-3")
    (values wm (first (wm-seats wm)) web w)))

(test a-jump-focuses-the-display-the-window-is-on
  (multiple-value-bind (wm seat web w) (jump-wm)
    (run-command wm #'focus-window w)
    (is (equal (list (monitor-on wm "DP-2") (monitor-on wm "DP-1") (monitor-on wm "DP-3"))
               (wm-monitors wm))
        "the display the context was last used on was focused on the way")
    (is (equal (list w (cell-of wm web "DP-2"))
               (multiple-value-list (keyboard-focus seat wm))))))

(test a-refused-jump-changes-nothing
  ;; F floats in "web", whose floats are hidden: a jump to it would show them.
  (multiple-value-bind (wm seat web w) (jump-wm)
    (let ((f (first (adopted-windows :f))))
      (register-also wm f)
      (add-floats (cell-of wm web "DP-2") (floats-in-box f))
      (setf (context-floats-shown-p web) nil)
      (hold wm "other" "DP-1" "DP-2" "DP-3")
      (dolist (window (list w f))
        (let* ((before (switch-readings wm seat))
               (warnings (warnings-from (lambda () (run-command wm #'focus-window window)))))
          (is (= 1 (length warnings)) "~S" warnings)
          (is (equal before (switch-readings wm seat)))
          (is-false (context-floats-shown-p web) "the floats were shown"))))))

(test a-jump-prefers-the-focused-displays-cell-among-those-with-the-window
  (multiple-value-bind (wm seat web w) (jump-wm)
    (tile-last (cell-of wm web "DP-1") w)
    (use-monitor wm (monitor-on wm "DP-2"))
    (run-command wm #'focus-window w)
    (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
    (is (equal (list w (cell-of wm web "DP-2"))
               (multiple-value-list (keyboard-focus seat wm))))))

;;; Moves name cells

(defun holds-on (wm context window)
  "The connectors of the displays on which CONTEXT's cell holds WINDOW."
  (loop for monitor in (wm-monitors wm)
        when (cell-holds-window-p (context-cell context monitor) window)
          collect (monitor-connector monitor) into connectors
        finally (return (sort connectors #'string<))))

(test a-window-moves-between-two-cells-of-one-context
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (let ((current (current-context wm)))
      (is (eq :moved (move-window-to-cell wm seat a far near)))
      (is (equal '("DP-2") (holds-on wm current a)))
      (is (eq :unchanged (move-window-to-cell wm seat a far far))))))

(test a-float-and-a-run-move-between-two-cells-of-one-context
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (let ((current (current-context wm))
          (f (first (adopted-windows :f))))
      (register-also wm f)
      (add-floats near (floats-in-box f))
      (is (eq :moved (move-float-to-cell wm seat f far near)))
      (is (equal '("DP-2") (holds-on wm current f)))
      (is (eq :unchanged (move-float-to-cell wm seat f far far)))
      (is (equal (list b) (move-items-to-cell wm seat (list b) near far)))
      (is (equal (list a b) (tree-windows (cell-tree near)))))))

(test a-window-in-two-cells-leaves-only-the-one-it-was-sent-from
  (dolist (move (list (lambda (wm seat w to from) (move-window-to-cell wm seat w to from))
                      (lambda (wm seat w to from)
                        (move-items-to-cell wm seat (list w) to from))))
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (let ((current (current-context wm))
            (web (find-context wm "web")))
        (tile-last far a)
        (funcall move wm seat a (cell-of wm web "DP-1") far)
        (is (equal '("DP-1") (holds-on wm current a)))
        (is (equal (list a) (tree-windows (cell-tree near))))
        (is (equal '("DP-1") (holds-on wm web a)))))))

(test detach-held-detaches-from-the-source-cell-alone
  (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat))
    (let ((web (find-context wm "web")))
      (tile-last far a)
      (tile-last (cell-of wm web "DP-1") a)
      (detach-held wm (list a) (cell-of wm web "DP-1") far)
      (is (equal '("DP-1") (holds-on wm (current-context wm) a)))
      (is (equal (list a) (tree-windows (cell-tree near)))))))

(test a-move-to-a-cell-of-no-context-is-an-error
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (declare (ignore far))
    (signals error (move-window-to-cell wm seat a (make-cell :minter (counting-minter)) near))
    (is (equal (list a) (tree-windows (cell-tree near))))))

(test detaching-from-a-context-takes-the-window-from-every-cell-and-warns-once
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (declare (ignore seat near))
    (tile-last far a)
    (let ((warnings (warnings-from
                     (lambda () (detach-from-context wm (list a) (current-context wm))))))
      (is (= 1 (length warnings)))
      (is (search "1 window now" (first warnings)) "the window is counted once: ~S" warnings))
    (is (null (holds-on wm (current-context wm) a)))))

;;; An overlay has a window in one of its cells at most

(defun pinned-near-wm ()
  "A TWO-DISPLAY-WM whose window :F is pinned on DP-1, with the pins' cells and :F:
\(values WM SEAT NEAR FAR PINS PIN-NEAR PIN-FAR F)."
  (multiple-value-bind (wm seat near far) (two-display-wm)
    (let ((pins (pinned-context wm))
          (f (first (adopted-windows :f))))
      (register-also wm f)
      (add-floats (cell-of wm pins "DP-1") (floats-in-box f))
      (values wm seat near far pins (cell-of wm pins "DP-1") (cell-of wm pins "DP-2") f))))

(test a-float-pinned-again-on-another-display-is-pinned-there-alone
  (multiple-value-bind (wm seat near far pins pin-near pin-far f) (pinned-near-wm)
    (declare (ignore far pins pin-near))
    (add-floats near (floats-in-box f))
    (is (eq :moved (move-float-to-cell wm seat f pin-far near)))
    (is (equal '("DP-2") (holds-on wm (pinned-context wm) f)))
    (is (null (holds-on wm (current-context wm) f)))))

(test a-tile-of-a-floating-container-pinned-again-is-pinned-there-alone
  (multiple-value-bind (wm seat near far pins pin-near pin-far f) (pinned-near-wm)
    (declare (ignore far pins pin-near))
    (let ((g (first (adopted-windows :g))))
      (register-also wm g)
      (arranged wm)
      (add-floats near (list (list (list 'share-h nil f g) '(10 10 50 50))))
      (arranged wm)
      (is (eq :moved (move-window-to-cell wm seat f pin-far near)))
      (is (equal '("DP-2") (holds-on wm (pinned-context wm) f))))))

(test a-pin-moves-from-one-display-to-another
  (multiple-value-bind (wm seat near far pins pin-near pin-far f) (pinned-near-wm)
    (declare (ignore near far pins))
    (is (eq :moved (move-window-to-cell wm seat f pin-far pin-near)))
    (is (equal '("DP-2") (holds-on wm (pinned-context wm) f)))))

(test a-window-pasted-into-the-pins-of-another-display-leaves-the-first
  (multiple-value-bind (wm seat near far pins pin-near pin-far f) (pinned-near-wm)
    (declare (ignore near far pins pin-near))
    (let ((g (first (adopted-windows :g)))
          (h (first (adopted-windows :h))))
      (register-also wm g h)
      (add-floats pin-far (list (list (list 'share-h nil g h) '(10 10 50 50))))
      (focus-in-order seat pin-far (list g) wm)
      (is-true (attach-to-cell wm seat (list f) pin-far :follow t))
      (is (equal '("DP-2") (holds-on wm (pinned-context wm) f))))))

(test a-window-of-the-sequence-pasted-on-another-display-is-in-both-cells
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (declare (ignore near))
    (is-true (attach-to-cell wm seat (list a) far))
    (is (equal '("DP-1" "DP-2") (holds-on wm (current-context wm) a)))))

(test attaching-to-a-context-leaves-alone-a-window-another-of-its-cells-holds
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore near))
    (let ((w (first (adopted-windows :w))))
      (register-also wm w)
      (attach-to-context wm seat (list b w) (current-context wm))
      (is (equal '("DP-2") (holds-on wm (current-context wm) b)))
      (is (equal '("DP-1") (holds-on wm (current-context wm) w)))
      (is (equal (list b) (tree-windows (cell-tree far))))
      (is (= 1 (count a (context-windows (current-context wm))))))))

;;; Where a window can be drawn

(test a-context-is-reached-in-a-cell-whose-display-is-not-held-elsewhere
  (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat near far))
    (let ((web (find-context wm "web")))
      (tile-last (cell-of wm web "DP-1") a)
      (tile-last (cell-of wm web "DP-2") a)
      (is (eq (cell-of wm web "DP-1") (cell-with-window wm web a)) "the focused one")
      (setf (monitor-held-context (monitor-on wm "DP-1")) (current-context wm))
      (is (eq (cell-of wm web "DP-2") (cell-with-window wm web a)) "over the focused one")
      (setf (monitor-held-context (monitor-on wm "DP-2")) (current-context wm))
      (is (eq (cell-of wm web "DP-1") (cell-with-window wm web a)) "all held"))))

(test an-overlay-is-reached-only-where-it-floats-the-window
  (multiple-value-bind (wm seat near far pins pin-near pin-far f) (pinned-near-wm)
    (declare (ignore seat near far pin-far))
    (is (eq pin-near (cell-with-window wm pins f)))
    (let ((g (first (adopted-windows :g))))
      (register-also wm g)
      (tile-last pin-near g)
      (is (null (cell-with-window wm pins g)) "a tile of the pins is not drawn"))))

;;; A jump to another display

(test a-window-two-displays-show-is-focused-on-the-one-named
  (multiple-value-bind (wm seat near far a) (two-display-wm)
    (tile-last far a)
    (focus-in-order seat near (list a) wm)
    (take-focus seat a wm (monitor-on wm "DP-2"))
    (is (equal (list a far) (multiple-value-list (keyboard-focus seat wm))))
    (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
    (user-focus seat a wm (monitor-on wm "DP-1"))
    (is (equal (list a near) (multiple-value-list (keyboard-focus seat wm))))))
