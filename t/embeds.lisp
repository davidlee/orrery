;;;; Embeds (SL-043): a leaf of one context's tree that shows another context's
;;;; tiles. The host stores the leaf, the home keeps the windows, and the host's
;;;; plan is evaluated from its shown tree. What an embed is, is ruled in RFC-003
;;;; section 2.7.

(in-package #:orrery/tests)

(def-suite* embeds :in :unit)

;;; The pure step

(defun shown-form (form owned &rest targets)
  "The literal of the tree the literal FORM shows to a host that holds OWNED. A
keyword in FORM is an embed of the context it names, and TARGETS is a plist of those
keywords and the literals of their trees."
  (labels ((embedded (form)
             (cond ((keywordp form) (embed form))
                   ((consp form) (list* (first form) (second form)
                                        (mapcar #'embedded (cddr form))))
                   (t form))))
    (tree-form (shown-tree (tree-of (embedded form))
                           owned
                           (lambda (embed)
                             (let ((target (getf targets (embed-context-id embed))))
                               (and target (tree-of (embedded target)))))))))

(test a-shown-tree-has-the-target-in-the-embeds-place
  (is (equal '(share-h () a (tabbed () x y) b)
             (shown-form '(share-h () a :k b) '(a b) :k '(tabbed () x y)))))

(test a-window-the-host-holds-is-left-out-of-the-embed
  (is (equal '(share-h () x (share-v () y z))
             (shown-form '(share-h () x :k) '(x) :k '(share-v () x y z)))))

(test an-embed-with-nothing-to-show-takes-no-space
  (is (equal '(share-h () a) (shown-form '(share-h () a :k) '(a))) "no such context")
  (is (equal '(share-h () a) (shown-form '(share-h () a :k) '(a) :k '(share-v ())))
      "an empty one")
  (is (equal '(share-h () a) (shown-form '(share-h () a :k) '(a x) :k '(share-v () x)))
      "one whose every window the host holds")
  (is (equal '(share-h () a b)
             (shown-form '(share-h () a (share-v () b :k)) '(a b)))
      "and leaves no container of one behind"))

(test an-embed-of-one-window-keeps-its-container
  "The container says where the embed is, so it does not collapse."
  (is (equal '(share-h () a (share-v () x))
             (shown-form '(share-h () a :k) '(a) :k '(share-v () x)))))

(test a-window-two-embeds-hold-is-shown-in-the-first
  (is (equal '(share-h () (share-v () x y) (share-v () z))
             (shown-form '(share-h () :k :j) '()
                         :k '(share-v () x y) :j '(share-v () x z)))))

(test an-embed-inside-a-target-is-not-shown
  (is (equal '(share-h () a (share-v () x))
             (shown-form '(share-h () a :k) '(a)
                         :k '(share-v () x :j) :j '(share-v () y)))))

(test an-embedded-strip-is-laid-out-as-a-share
  (is (equal '(share-v () a (share-h () x y))
             (shown-form '(share-v () a :k) '(a) :k '(run-h () x y)))))

(test an-embed-gives-its-target-its-weight-and-width
  (let* ((leaf (embed :k))
         (shown (shown-tree (container 'share-h
                                       :children (list (child 'a)
                                                       (child leaf 3 '(:minimised :on) 1/2)))
                            '(a)
                            (constantly (tree-of '(share-v () x)))))
         (child (second (container-children shown))))
    (is (= 3 (child-weight child)))
    (is (= 1/2 (child-width child)))
    (is (minimised-p child))))

(test a-tree-without-embeds-is-its-own-shown-tree
  (let ((tree (tree-of '(share-h () a (share-v () b c)))))
    (is (eq tree (shown-tree tree '(a b c) (constantly nil))))))

(test an-embed-is-no-window
  (let ((leaf (embed :k)))
    (is (equal '(a) (tree-windows (tree-of `(share-h () a ,leaf)))))
    (is (null (item-windows leaf)))
    (is (null (open-windows leaf)))
    (is (equal (list leaf) (tree-embeds (tree-of `(share-h () a (share-v () b ,leaf))))))))

;;; A host and its home

(defun embed-context (wm context)
  "Put an embed of CONTEXT last in the root of the current cell of WM; return it."
  (let ((leaf (embed (context-id context))))
    (edit-tree (presented-cell wm)
               (lambda (tree) (tree-insert tree leaf :last)))
    leaf))

(defun host-wm (&key (tree '(share-h () a b)) (home '(tabbed () x y)) (focus '(b a))
                     home-focus contexts)
  "A WM of 800 by 600 whose current context tiles TREE and an embed of the context
\"home\", which tiles HOME. FOCUS and HOME-FOCUS are the focus orders of the two."
  (let ((wm (wm-with-output
             (make-test-wm :tree tree :focus focus
                           :contexts (cons (list :tree home :name "home" :focus home-focus)
                                           contexts))
             :out 800 600)))
    (embed-context wm (find-context wm "home"))
    wm))

(defun home-cell (wm)
  (context-cell (find-context wm "home")))

(defun shown-plan-windows (wm)
  "The windows WM's current cell would show now, visible or not, in plan order."
  (mapcar #'car (plan-windows (fresh-plan wm))))

(defun stored-plan-current-p (wm)
  "True when the current cell's stored plan is current to what it shows."
  (orrery.wm::cell-plan-current-p wm (presented-cell wm)))

(defun store-plans (wm)
  "Replan each shown cell of WM, as ARRANGE does but with no zoom, and send nothing."
  (dolist (cell (shown-cells wm))
    (multiple-value-call #'replan cell (plan-inputs wm cell))))

(test a-host-lays-out-its-own-windows-and-its-homes
  (let ((wm (host-wm)))
    (is (equal '(a b x y) (shown-plan-windows wm)))
    (is (equal '(a b x y) (held-windows wm (presented-cell wm))))
    (is (eq (presented-cell wm) (showing-cell 'x wm)))))

(test the-homes-windows-stay-members-of-the-home-alone
  (let ((wm (host-wm)))
    (is (not (cell-holds-window-p (presented-cell wm) 'x)))
    (is (equal (list (home-cell wm)) (window-cells wm 'x)))
    (is (equal '(tabbed () x y) (cell-tree-form (home-cell wm))))))

(test a-hosts-own-float-is-left-out-of-the-embed
  (let ((wm (host-wm)))
    (add-floating (presented-cell wm) (child 'x 1 '() nil (rect 0 0 1/2 1/2)))
    (is (equal '(a b y x) (shown-plan-windows wm)) "once, as the float")))

(test a-window-opened-or-closed-at-home-comes-and-goes-in-the-host
  (let* ((wm (host-wm))
         (home (home-cell wm)))
    (edit-tree home (lambda (tree) (tree-insert tree 'z :last)))
    (is (equal '(a b x y z) (shown-plan-windows wm)))
    (cell-remove-windows home '(x y z))
    (is (equal '(a b) (shown-plan-windows wm)))
    (edit-tree home (lambda (tree) (tree-insert tree 'w :last)))
    (is (equal '(a b w) (shown-plan-windows wm)) "the embed was still there")))

(test an-embed-of-a-context-that-is-gone-shows-nothing
  (let ((wm (host-wm)))
    (embed-context wm (orrery.wm::make-context "gone" 99 (make-cell :minter (counting-minter))))
    (is (equal '(a b x y) (shown-plan-windows wm)))))

(test a-context-does-not-show-itself
  (let ((wm (make-test-wm :tree '(share-h () a b) :area '(0 0 100 100))))
    (embed-context wm (current-context wm))
    (is (equal '(a b) (shown-plan-windows wm)))))

(test a-stored-plan-is-current-until-the-host-or-the-home-changes
  (let ((wm (host-wm)))
    (store-plans wm)
    (is-true (stored-plan-current-p wm))
    (is-true (stored-plan-current-p wm) "and stays so when asked again")
    (edit-tree (home-cell wm) (lambda (tree) (tree-insert tree 'z :last)))
    (is (not (stored-plan-current-p wm)) "the home changed")
    (store-plans wm)
    (is-true (stored-plan-current-p wm))
    (add-floating (presented-cell wm) (child 'x 1 '() nil (rect 0 0 1/2 1/2)))
    (is (not (stored-plan-current-p wm)) "the host floats one of the home's")))

(test a-window-minimised-at-home-is-suppressed-in-the-host
  (let* ((wm (host-wm))
         (host (presented-cell wm)))
    (edit-marks (home-cell wm) 'x (constantly '(:minimised :on)))
    (is-true (suppressed-in-p 'x host wm))
    (is (not (suppressed-in-p 'y host wm)))
    (is (equal '(a b y) (focusable-windows wm host)))
    (is (null (focusable-cell 'x wm)))))

(test each-host-opens-the-tab-it-focused-last
  (let* ((wm (host-wm :home-focus '(x)
                      :contexts '((:tree (share-h () c) :name "other" :focus (c)))))
         (seat (first (wm-seats wm)))
         (first-host (current-context wm))
         (other (find-context wm "other")))
    (flet ((open-tab ()
             (find-if (lambda (window) (member window '(x y)))
                      (remove-if-not (lambda (window)
                                       (placement-visible-p
                                        (plan-placement (fresh-plan wm) window)))
                                     (shown-plan-windows wm)))))
      (run-command wm #'click-focus seat 'y wm)
      (switch-to-context wm other)
      (embed-context wm (find-context wm "home"))
      (run-command wm #'click-focus seat 'x wm)
      (is (eq 'x (open-tab)))
      (switch-to-context wm first-host)
      (is (eq 'y (open-tab))))))

(test a-context-that-holds-only-an-embed-is-not-blank
  (let ((wm (host-wm :tree '(share-h ()) :focus '())))
    (is (not (context-blank-p (current-context wm))))))

(test a-saved-tree-leaves-embeds-out
  "Until the format can hold one (SL-043 step 4)."
  (is (equal '() (nth 4 (orrery.model::encode-tree
                         (container 'share-h :id "r" :children (list (child (embed "k"))))
                         '())))))

;;; The focus, across the edge and inside

(defun focused-after (wm command &rest arguments)
  "The window WM's seat has in focus after COMMAND, called with ARGUMENTS."
  (apply #'run-command wm command arguments)
  (keyboard-focus (wm-seat wm) wm))

(test the-focus-crosses-the-edge-of-an-embed-by-direction
  (let ((wm (host-wm :home '(share-v () x y) :focus '(a b))))
    (is (eq 'x (focused-after wm #'focus-right)))
    (is (eq 'y (focused-after wm #'focus-down)) "and goes on inside")
    (is (eq 'b (focused-after wm #'focus-left)) "and comes out")))

(test the-focus-steps-through-an-embed-in-the-hosts-order
  (let ((wm (host-wm)))
    (is (equal '(b x y a)
               (loop repeat 4 collect (focused-after wm #'focus-next))))))

(test a-focus-taken-in-an-embed-is-the-hosts-alone
  (let* ((wm (host-wm :home-focus '(y x)))
         (seat (wm-seat wm)))
    (run-command wm #'click-focus seat 'y wm)
    (is (eq 'y (seat-focus seat (presented-cell wm) wm)))
    (is (eq 'x (seat-focus seat (home-cell wm) wm)))))

(test a-switch-to-a-minimised-window-of-an-embed-opens-it-at-home
  (let* ((wm (host-wm))
         (seat (wm-seat wm)))
    (focus-in-order seat (presented-cell wm) '(x a))
    (run-command wm #'minimise-item wm (presented-cell wm) 'x)
    (is (equal '(x) (cell-suppressed-windows (home-cell wm))) "minimised at home")
    (preview-candidate wm)
    (run-command wm #'commit-pending seat wm)
    (is (null (cell-suppressed-windows (home-cell wm))))
    (is (eq 'x (seat-focus seat (presented-cell wm) wm)))))

;; The step holds a container by its id, so it finds the copy the host shows: z is the
;; host's own, so the embed's root is rebuilt without it.
(test a-step-onto-a-container-of-an-embed-takes-its-window-on-commit
  (let* ((wm (host-wm :tree '(share-h () a z) :home '(share-v () (tabbed () x y) z)
                      :focus '(y a)))
         (seat (wm-seat wm))
         (tabs (tree-container-of (cell-tree (home-cell wm)) 'x)))
    (start-stepping seat (presented-cell wm) tabs)
    (run-command wm #'commit-pending seat wm)
    (is (eq 'y (seat-focus seat (presented-cell wm) wm)) "the tab focused last")))

(test restore-last-opens-a-window-minimised-in-an-embed
  (let ((wm (drawn-host-wm)))
    (run-command wm #'minimise-item wm (presented-cell wm) (called wm 'x))
    (is (eq (called wm 'x) (focused-after wm #'restore-last)))
    (is (null (cell-suppressed-windows (home-cell wm))))))

(test an-embed-folded-in-its-host-opens-there-and-not-at-home
  "Its mark is on the leaf, the host's, whichever of its windows is opened."
  (let* ((wm (host-wm))
         (host (presented-cell wm))
         (leaf (first (tree-embeds (cell-tree host))))
         (home (cell-tree (home-cell wm))))
    (flet ((folded-p () (minimised-p (tree-child (cell-tree host) leaf))))
      (run-command wm #'minimise-item wm host home)
      (is-true (folded-p))
      (is (equal '(a b) (focusable-windows wm host)))
      (run-command wm #'restore-item host 'x wm)
      (is (not (folded-p)))
      (is (eq home (cell-tree (home-cell wm)))))))

;;; The pointer

(defun drawn-host-wm (&key (tree '(share-h () a b)) (home '(tabbed () x y)) (focus '(b a)))
  "A HOST-WM of adopted windows named in TREE and HOME, its plan stored and drawn when
run under WITH-DRAG-SESSION."
  (let* ((windows (windows-by-name 'a 'b 'x 'y 'z))
         (wm (host-wm :tree (sublis windows tree) :home (sublis windows home)
                      :focus (sublis windows focus))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    (let ((*wm* wm))
      (manage-sent wm)
      (rendered wm))
    wm))

(test a-press-on-a-tab-of-an-embed-focuses-its-window
  (with-titled-drag-session
    (let ((wm (drawn-host-wm)))
      (press-bar wm (called wm 'y) 1000 :released t)
      (is (equal '(y) (keyboards wm)))
      (press-bar wm (called wm 'x) 2000 :released t)
      (is (equal '(x) (keyboards wm))))))

(test a-press-on-the-bar-of-a-window-minimised-in-an-embed-opens-it
  (with-titled-drag-session
    (let ((wm (drawn-host-wm :home '(share-v () x y))))
      (run-command wm #'minimise-item wm (presented-cell wm) (called wm 'x))
      (let ((*wm* wm)) (manage-sent wm) (rendered wm))
      (press-bar wm (called wm 'x) 1000 :released t)
      (is (equal '(x) (keyboards wm)))
      (is (null (cell-suppressed-windows (home-cell wm)))))))

(test a-drag-of-a-window-in-an-embed-does-not-start
  "Until drags know the home: a drag writes the host's tree (SL-043 step 3)."
  (with-titled-drag-session
    (let* ((wm (drawn-host-wm :home '(share-v () x y)))
           (seat (wm-seat wm))
           (trees (list (cell-tree (presented-cell wm)) (cell-tree (home-cell wm)))))
      (dolist (command (list #'drag-resize #'drag-under-pointer))
        (manage-after-posting wm (pressing seat '(790 . 290) command))
        (is (equal '(x) (keyboards wm)) "the press still focuses")
        (is (null (seat-drag seat))))
      (is (equal trees (list (cell-tree (presented-cell wm))
                             (cell-tree (home-cell wm))))))))

;;; The selection, inside and no further than the target's root

(test the-selection-climbs-an-embed-to-its-root-and-comes-back
  (let ((wm (host-wm :home '(share-h () (tabbed () x y) z) :focus '(a x))))
    (flet ((selected-after (command)
             (run-command wm command)
             (let ((container (run-command wm #'selected-container wm)))
               (and container (tree-form container)))))
      (is (equal '(tabbed () x y) (selected-after #'select-parent)))
      (is (equal '(share-h () (tabbed () x y) z) (selected-after #'select-parent)))
      (is (equal '(share-h () (tabbed () x y) z) (selected-after #'select-parent))
          "no further")
      (is (equal '(tabbed () x y) (selected-after #'select-child)))
      (is (null (selected-after #'select-child))))))

(test a-selection-in-an-embed-is-outlined-in-the-host
  "Also where the host holds one of the home's windows, so that it shows a copy."
  (with-drag-session
    (dolist (tree '((share-h () a b) (share-h () a z)))
      (let* ((*style* (outline-style))
             (wm (drawn-host-wm :tree tree :home '(share-v () x y z) :focus '(a x))))
        (is (null (outline-strips wm)))
        (run-command wm #'select-parent)
        (is (= 4 (length (outline-strips wm))))))))

(test focus-next-sibling-stays-among-what-the-embed-shows
  (let ((wm (host-wm :tree '(share-h () a y) :home '(share-v () x y z) :focus '(a x))))
    (is (eq 'z (focused-after wm #'focus-next-sibling)) "y is the host's own tile")
    (is (eq 'x (focused-after wm #'focus-next-sibling)))))

(test an-edit-in-an-embed-is-stored-at-home
  (let* ((wm (host-wm))
         (host (presented-cell wm))
         (tree (cell-tree host)))
    (run-command wm #'edit-holding-tree host 'x (lambda (held) (tree-swap held 'x :next)))
    (is (equal '(tabbed () y x) (cell-tree-form (home-cell wm))))
    (is (eq tree (cell-tree host)))))

(test close-window-closes-no-whole-embed
  "As it closes no whole context (RFC-003, R5)."
  (let ((wm (drawn-host-wm :focus '(a x))))
    (is (equal '(x) (closes-asked wm)))
    (run-command wm #'select-parent)
    (is (null (closes-asked wm)))))
