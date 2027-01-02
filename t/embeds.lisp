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
             (cond ((keywordp form) (embed form :m))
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
  (let* ((leaf (embed :k :m))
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
  (let ((leaf (embed :k :m)))
    (is (equal '(a) (tree-windows (tree-of `(share-h () a ,leaf)))))
    (is (null (item-windows leaf)))
    (is (null (open-windows leaf)))
    (is (equal (list leaf) (tree-embeds (tree-of `(share-h () a (share-v () b ,leaf))))))))

(test a-group-with-an-open-embed-is-not-minimised
  (let ((leaf (embed :k :m)))
    (loop for (form minimised) in
          `(((tabbed () (:minimised x) ,leaf) nil)
            ((overlay () (:minimised x) (share-v () (:minimised y) ,leaf)) nil)
            ((tabbed () (:minimised x) (:minimised ,leaf)) t)
            ((tabbed () (:minimised x) (:minimised (share-v () (:minimised y) ,leaf))) t))
          for tree = (tree-of `(share-h () a ,form))
          do (is (eq minimised (and (minimised-p (second (container-children tree))) t))
                 "~S" form))))

(test a-window-joins-a-group-whose-open-content-is-an-embed
  (let* ((leaf (embed :k :m))
         (tree (tree-of `(share-h () a (tabbed () (:minimised x) ,leaf) b))))
    (is-tree `(share-h () (tabbed () a (:minimised x) ,leaf) b)
             (travel-selection nil tree 'a (row-history 'a) :right #'tree-join))))

(test a-run-of-a-minimised-window-and-an-embed-moves-as-with-an-open-window
  (flet ((moved (last)
           (with-run ((tree history selection)
                      `(master-stack (:ratio 3/5 :left-max 1) m l (:minimised x) ,last)
                      'x last)
             (subst 'last last
                    (tree-form (travel-selection selection tree 'x history :top
                                                 #'tree-move))))))
    (is (equal (moved 'y) (moved (embed :k :m))))))

;;; A host and its home

(defun place-embed (wm context)
  "Put an embed of CONTEXT last in the root of the current cell of WM; return it."
  (let ((leaf (embed-of wm context)))
    (tile-last (presented-cell wm) leaf)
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
    (place-embed wm (find-context wm "home"))
    wm))

(defun home-cell (wm &optional (name "home"))
  (cell-of wm name))

(defun shown-plan-windows (wm)
  "The windows WM's current cell would show now, visible or not, in plan order."
  (mapcar #'car (plan-windows (fresh-plan wm))))

(defun stored-plan-current-p (wm)
  "True when the current cell's stored plan is current to what it shows."
  (orrery.wm::cell-plan-current-p wm (presented-cell wm)))

(defun store-plans (wm)
  "Replan each shown cell of WM, as ARRANGE does but with no zoom, and send nothing."
  (dolist (cell (shown-cells wm))
    (replan cell (plan-inputs wm cell))))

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
    (place-embed wm (orrery.wm::make-context "gone" 99 '()))
    (is (equal '(a b x y) (shown-plan-windows wm)))))

(test a-context-does-not-show-itself
  (let ((wm (make-test-wm :tree '(share-h () a b) :area '(0 0 100 100))))
    (place-embed wm (current-context wm))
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
      (place-embed wm (find-context wm "home"))
      (run-command wm #'click-focus seat 'x wm)
      (is (eq 'x (open-tab)))
      (switch-to-context wm first-host)
      (is (eq 'y (open-tab))))))

(test a-context-that-holds-only-an-embed-is-not-blank
  (let ((wm (host-wm :tree '(share-h ()) :focus '())))
    (is (not (context-blank-p (current-context wm))))))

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

;; A host remembers an embed's window only once it is focused there.
(defun sole-embed-wm (&rest arguments)
  "A HOST-WM whose current context holds nothing but the embed."
  (apply #'host-wm :tree '(share-h ()) :focus '() arguments))

(test a-host-with-no-focus-of-its-own-takes-the-homes
  (let ((wm (sole-embed-wm :home-focus '(x y))))
    (is (eq 'y (keyboard-focus (wm-seat wm) wm)) "the one focused last at home")
    (is-true (fresh-visible-p wm 'y) "so its tab is the open one")
    (is (eq 'x (focused-after wm #'focus-next)) "and the keys go on from it")))

(test a-host-of-a-home-never-focused-takes-its-first-window
  (is (eq 'x (focused-after (sole-embed-wm) #'values))))

(test a-host-whose-own-last-window-leaves-falls-back-to-its-embed
  (let* ((wm (host-wm :tree '(share-h () a) :focus '(a) :home-focus '(x y)))
         (host (presented-cell wm)))
    (is (eq 'a (keyboard-focus (wm-seat wm) wm)) "its own first")
    (cell-remove-windows host '(a))
    (forget-cell-windows wm host '(a))
    (is (eq 'y (keyboard-focus (wm-seat wm) wm)))))

(test a-host-takes-no-minimised-window-of-its-embed
  (let ((wm (sole-embed-wm :home-focus '(x y))))
    (edit-marks (home-cell wm) 'y (constantly '(:minimised :on)))
    (is (eq 'x (keyboard-focus (wm-seat wm) wm)))
    (edit-marks (home-cell wm) 'x (constantly '(:minimised :on)))
    (is (null (keyboard-focus (wm-seat wm) wm)))))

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

(defun offered-windows (wm)
  "The windows WM's switcher offers, in order."
  (mapcar #'occurrence-window (switch-occurrences (wm-seat wm) wm)))

(test the-switcher-offers-an-embeds-windows-never-focused-in-the-host
  (let* ((wm (host-wm :home '(tabbed () x y z) :home-focus '(x z y)))
         (host (presented-cell wm))
         (seat (wm-seat wm)))
    (is (equal '(a b y z x) (offered-windows wm)) "after the host's, as the home has them")
    (run-command wm #'click-focus seat 'x wm)
    (is (equal '(x a b y z) (offered-windows wm)) "each once")
    (setf (seat-gesture seat)
          (switch-step (start-switch (switch-occurrences seat wm)) :previous)
          (seat-gesture seat) (switch-step (seat-gesture seat) :previous))
    (run-command wm #'commit-pending seat wm)
    (is (eq 'z (seat-focus seat host wm)) "a switch to one focuses it in the host")))

(test the-switcher-offers-the-windows-of-a-sole-embed
  (is (equal '(y x) (offered-windows (sole-embed-wm :home-focus '(x y))))))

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

(defun drawn-host-wm (&key (tree '(share-h () a b)) (home '(tabbed () x y)) (focus '(b a))
                           second)
  "A HOST-WM of adopted windows named in TREE and HOME, its plan stored and drawn when
run under WITH-DRAG-SESSION. With SECOND, a further embed, last, shows a context of that
name, which tiles SECOND."
  (let* ((windows (windows-by-name 'a 'b 'x 'y 'z))
         (wm (host-wm :tree (sublis windows tree) :home (sublis windows home)
                      :focus (sublis windows focus)
                      :contexts (and second
                                     `((:tree ,(sublis windows second) :name "second"))))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    (when second (place-embed wm (find-context wm "second")))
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

;;; Minimising the whole embed (IMP-224): its mark is the host's leaf, as for any item.

(defun embed-bar-subject (wm)
  "The subject of the bar that names WM's embed, as its chrome now draws it: the
embedded root, recomposed whenever the host is."
  (loop for item in (desired-chrome-of wm)
        thereis (find-if #'embedded-p (mapcar #'press-region-subject
                                              (chrome-item-press-regions item)))))

(defun embed-folded-p (wm)
  "Whether the leaf of WM's embed is minimised in the host."
  (let ((host (presented-cell wm)))
    (minimised-p (tree-child (cell-tree host) (first (tree-embeds (cell-tree host)))))))

(test a-double-click-on-the-name-of-an-embed-minimises-it-in-the-host-and-a-click-restores
  "DEC-433."
  (with-titled-drag-session
    (let ((wm (stacked-embed-wm)))
      (press-bar wm (embed-bar-subject wm) 1000 :mouse nil)
      (press-bar wm (embed-bar-subject wm) 1100 :mouse nil)
      (is-true (embed-folded-p wm))
      (is (equal '(share-v () x y) (home-form wm)) "the home is untouched")
      (press-bar wm (embed-bar-subject wm) 2000 :mouse nil)
      (is (not (embed-folded-p wm)))
      (is (member (first (keyboards wm)) '(x y)) "focused in the embed"))))

(test minimise-with-the-whole-embed-selected-minimises-it-in-the-host
  (let ((wm (host-wm :home '(share-v () x y) :focus '(a x))))
    (select-up wm 1)
    (run-command wm #'minimise)
    (is-true (embed-folded-p wm))
    (is (equal '(a b) (focusable-windows wm (presented-cell wm))))))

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

(test a-command-on-the-windows-selected-in-an-embed-passes-over-the-hosts-own
  "The host tiles x itself, so the container selected in the embed shows y and z there."
  (with-drag-session
    (flet ((selected ()
             (select-up (drawn-host-wm :tree '(share-h () a x) :focus '(a y)
                                       :home '(share-h () (tabbed () x y z) b))
                        1)))
      (is (equal '(y z) (closes-asked (selected))))
      (let ((wm (selected)))
        (run-command wm #'copy-windows)
        (is (equal '(y z) (mapcar #'window-proxy (wm-copied-windows wm)))))
      (dolist (command '(detach-window cut-windows))
        (let ((wm (selected)))
          (command-warnings wm command)
          (is (equal '(share-h () (tabbed () x) b) (home-form wm)) "~S" command)
          (is (equal '(share-h () a x :embed) (host-form wm)) "~S" command)))
      (let ((wm (selected)))
        (run-command wm #'swap-context-next)
        (let ((next (first (last (context-sequence wm)))))
          (run-command wm #'attach-to-next-context)
          (is (equal '(share-h () y z) (stored-form-by-name (cell-of wm next)))))))))

;;; Edits (SL-043 step 3): the "In an embed" column of rfc-003-command-targets.md

(defun stored-form-by-name (cell)
  "The literal of CELL's stored tree, each window by its name and each embed as :EMBED."
  (labels ((named (form)
             (cond ((embed-p form) :embed)
                   ((consp form) (mapcar #'named form))
                   ((typep form 'orrery.wm::window) (window-proxy form))
                   (t form))))
    (named (cell-tree-form cell))))

(defun host-form (wm)
  (stored-form-by-name (presented-cell wm)))

(defun home-form (wm &optional (name "home"))
  (stored-form-by-name (home-cell wm name)))

(defun whole-embed-selected (wm)
  "WM, a HOST-WM with the focus in its embed's root, with the whole embed selected."
  (select-up wm 1))

(defun command-call (wm call)
  "Run CALL, a list of a command and its arguments, on WM."
  (apply #'run-command wm (first call) (rest call)))

(test a-command-that-arranges-acts-in-the-home
  "On the container of the focus, the host's tree as it was."
  (loop for (call expected)
          in `(((swap-next) (share-v () y x z))
               ((demote) (share-v () y z x))
               ((rotate-next) (share-v () z x y))
               ((mirror) (share-v () z y x))
               ((set-rule tabbed) (tabbed () x y z))
               ((apply-rule tabbed) (tabbed () x y z))
               ((move-down) (share-v () y x z))
               ((group :bottom tabbed) (share-v () ((tabbed () x y) 2) z)))
        do (let* ((wm (host-wm :home '(share-v () x y z) :focus '(a x)))
                  (host (cell-tree (presented-cell wm))))
             (command-call wm call)
             (is (equal expected (home-form wm)) "~S" call)
             (is (eq host (cell-tree (presented-cell wm))) "~S changed the host" call))))

(test group-does-not-reach-across-the-edge-of-an-embed
  (loop for (focus side) in '(((a x) :left) ((y b) :right))
        do (let* ((wm (host-wm :home '(share-h () x y) :focus focus))
                  (before (list (host-form wm) (home-form wm))))
             (run-command wm #'group side 'tabbed)
             (is (equal before (list (host-form wm) (home-form wm))) "~S" focus))))

(test the-root-rule-is-the-hosts-wherever-the-focus-is
  (let ((wm (host-wm :focus '(a x))))
    (run-command wm #'set-rule 'share-v :root)
    (is (equal '(share-v () a b :embed) (host-form wm)))
    (is (equal '(tabbed () x y) (home-form wm)))))

(test a-root-only-rule-is-taken-by-a-home-and-refused-inside-it
  "The target is a root where it is stored; a container in it is none."
  (let ((wm (whole-embed-selected (host-wm :focus '(a x)))))
    (run-command wm #'set-rule 'run-h)
    (is (equal '(run-h () x y) (home-form wm))))
  (let ((wm (host-wm :home '(share-v () (tabbed () x y) z) :focus '(a x))))
    (is (= 1 (length (command-warnings wm #'set-rule 'run-h))))
    (is (equal '(share-v () (tabbed () x y) z) (home-form wm)))))

(test an-edit-made-in-one-host-shows-in-another
  (let ((wm (host-wm :home '(share-v () x y) :focus '(a x)
                     :contexts '((:tree (share-h () c) :name "other" :focus (c))))))
    (run-command wm #'swap-next)
    (switch-to-context wm (find-context wm "other"))
    (place-embed wm (find-context wm "home"))
    (is (equal '(c y x) (shown-plan-windows wm)))))

(test a-run-in-an-embed-is-grouped-at-home
  (let ((wm (host-wm :home '(share-v () x y z) :focus '(a x))))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (run-command wm #'group-span 'tabbed)
    (is (equal '(share-v () ((tabbed () x y) 2) z) (home-form wm)))))

(test a-command-that-places-acts-on-the-whole-embed-in-the-host
  (loop for (call expected)
          in `(((swap-previous) (share-h () a :embed b))
               ((promote) (share-h () :embed a b))
               ((move-left) (share-h () a :embed b))
               ((move-up) (share-v () :embed (share-h () a b)))
               ((group :left tabbed) (share-h () a ((tabbed () b :embed) 2))))
        do (let* ((wm (whole-embed-selected (host-wm :focus '(a y))))
                  (home (cell-tree (home-cell wm))))
             (command-call wm call)
             (is (equal expected (host-form wm)) "~S gave ~S" call (host-form wm))
             (is (eq home (cell-tree (home-cell wm))) "~S changed the home" call)
             (command-call wm '(swap-next))
             (is (eq home (cell-tree (home-cell wm))) "~S lost the selection" call))))

(test a-command-that-arranges-acts-inside-the-whole-embed-selected
  (let ((wm (whole-embed-selected (host-wm :focus '(a y)))))
    (run-command wm #'set-rule 'share-v)
    (is (equal '(share-v () x y) (home-form wm)))
    (is (equal '(share-h () a b :embed) (host-form wm)))))

(test a-whole-embed-joins-a-container-as-one-item
  (let* ((wm (whole-embed-selected
              (host-wm :tree '(share-h () a (share-v () b c)) :focus '(a y))))
         (home (cell-tree (home-cell wm)))
         (*entry-policy* :last))
    (run-command wm #'join-left)
    (is (equal '(share-h () a (share-v () b c :embed)) (host-form wm)))
    (is (eq home (cell-tree (home-cell wm))))))

(test a-whole-embed-groups-with-a-window-beside-it-in-one-tab
  "ISS-102: the tab group holds the embed too, so it is no partner, as for a window."
  (let* ((wm (host-wm :tree '(share-h () a (tabbed () b c)) :focus '(a x)))
         (host (presented-cell wm))
         (embed (first (tree-embeds (cell-tree host)))))
    (edit-tree host (lambda (tree)
                      (tree-insert (tree-remove-windows tree (list embed)) embed '(:beside b :right))))
    (is (equal '(share-h () a (tabbed () (share-h () b :embed) c)) (host-form wm))
        "fixture: the embed shares a tab with b")
    (whole-embed-selected wm)
    (run-command wm #'group-left)
    (is (equal '(share-h () a (tabbed () (share-h () b :embed) c)) (host-form wm)))
    (run-command wm #'group :left 'share-v)
    (is (equal '(share-h () a (tabbed () (share-v () b :embed) c)) (host-form wm)))))

(test a-whole-embed-joins-its-neighbour
  (let* ((wm (whole-embed-selected
              (host-wm :tree '(share-h () a b) :focus '(a y))))
         (home (cell-tree (home-cell wm))))
    (run-command wm #'join-left)
    (is (equal '(share-h () a (share-v () b :embed)) (host-form wm)))
    (is (eq home (cell-tree (home-cell wm)))))
  (with-column-rule ('share-v)
    (let* ((wm (whole-embed-selected
                (host-wm :tree '(run-h (:column-rule tabbed) a b)
                         :focus '(a y))))
           (home (cell-tree (home-cell wm))))
      (run-command wm #'join-left)
      (is (equal '(run-h (:column-rule tabbed) a (tabbed () b :embed))
                 (host-form wm)))
      (is (eq home (cell-tree (home-cell wm)))))))

(test an-embed-moves-round-another-embed
  "An embed is enough to move beside: a host need hold no window."
  (let ((wm (whole-embed-selected
             (host-wm :tree '(share-h ()) :focus '(x)
                      :contexts '((:tree (share-h () z) :name "second"))))))
    (place-embed wm (find-context wm "second"))
    (run-command wm #'move-down)
    (is (equal '(share-v () :embed :embed) (host-form wm)))))

(test unwrap-is-refused-on-a-whole-embed
  (let ((wm (whole-embed-selected (host-wm :focus '(a y)))))
    (is (= 1 (length (command-warnings wm #'unwrap))))
    (is (equal '(tabbed () x y) (home-form wm)))
    (is (equal '(share-h () a b :embed) (host-form wm)))))

(defun weight-in (cell item)
  (child-weight (tree-child (cell-tree cell) item)))

(test an-inner-edge-resizes-in-the-home-and-an-outer-edge-in-the-host
  (with-minimum-share
    (let* ((wm (host-wm :home '(share-v () x y) :focus '(a y)))
           (host (presented-cell wm))
           (leaf (first (tree-embeds (cell-tree host)))))
      (run-command wm #'grow-up)
      (is (< 1 (weight-in (home-cell wm) 'y)))
      (is (= 1 (weight-in host leaf)))
      (let ((home (cell-tree (home-cell wm))))
        (run-command wm #'grow-left)
        (is (< 1 (weight-in host leaf)) "from a window of the embed")
        (run-command wm #'shrink-left)
        (is (= 1 (weight-in host leaf)))
        (whole-embed-selected wm)
        (run-command wm #'grow-left)
        (is (< 1 (weight-in host leaf)) "with the whole embed selected")
        (is (eq home (cell-tree (home-cell wm))))))))

(test cycle-column-width-steps-the-hosts-column-that-holds-the-embed
  (let* ((orrery.commands::*column-width-presets* '(1/3 1/2))
         (wm (host-wm :tree '(run-h () a b) :focus '(a y)))
         (host (presented-cell wm))
         (leaf (first (tree-embeds (cell-tree host)))))
    (run-command wm #'cycle-column-width)
    (is (member (child-width (tree-child (cell-tree host) leaf)) '(1/3 1/2)))))

(test swap-last-stays-within-one-tree
  (let ((wm (host-wm :focus '(a y))))
    (run-command wm #'swap-last)
    (is (equal '(tabbed () x y) (home-form wm)))
    (is (equal '(share-h () a b :embed) (host-form wm)))))

;;; Across the edge

(defparameter *embed-edge-cases*
  '((move-left join-left (share-h () a b y :embed))
    (move-right join-right (share-h () a b :embed y))
    (move-down join-down (share-h () a b (share-v () :embed y))))
  "A window leaving an embed past its edge: (MOVE-COMMAND JOIN-COMMAND EXPECTED-HOST).")

(defun check-embed-edge (command expected)
  "Check that COMMAND leaves EXPECTED in the host, the home unchanged, y focused."
  (let* ((wm (host-wm :home '(share-v () x y) :focus '(a y)))
         (home (cell-tree (home-cell wm))))
    (run-command wm command)
    (is (equal expected (host-form wm)) "~S" command)
    (is (eq home (cell-tree (home-cell wm))))
    (is (eq 'y (keyboard-focus (wm-seat wm) wm)))))

(test a-window-moved-past-the-edge-of-an-embed-is-attached-in-the-host
  "Beside the embed, where the home keeps it (RFC-003 section 2.7)."
  (loop for (command nil expected) in *embed-edge-cases*
        do (check-embed-edge command expected)))

(test a-window-in-an-embed-joins-inside-its-home
  (let* ((wm (host-wm :home '(share-v () x (share-h () y z)) :focus '(a x)))
         (host (cell-tree (presented-cell wm)))
         (*entry-policy* :last))
    (run-command wm 'join-down)
    (is (equal '(share-v () (share-h () y z x)) (home-form wm))
        "join-down in the home")
    (is (eq host (cell-tree (presented-cell wm))) "the host's tree changed"))
  (loop for (nil command expected) in *embed-edge-cases*
        do (check-embed-edge command expected)))

(test a-window-leaving-an-embed-in-a-strip-follows-the-column-rule
  "Beside the embed, in the host's strip, where the home keeps it."
  (with-column-rule ('share-v)
    (let* ((wm (host-wm :tree '(run-h (:column-rule tabbed) a b)
                        :home '(share-v () x y) :focus '(a y)))
           (home (cell-tree (home-cell wm))))
      (run-command wm #'move-down)
      (is (equal '(run-h (:column-rule tabbed) a b (tabbed () :embed y))
                 (host-form wm)))
      (is (eq home (cell-tree (home-cell wm))))
      (is (eq 'y (keyboard-focus (wm-seat wm) wm))))))

(test a-run-moved-past-the-edge-is-attached-without-what-the-host-holds
  (let ((wm (host-wm :tree '(share-h () a y) :home '(share-v () (share-h () x y) z)
                     :focus '(a x))))
    (select-up wm 1)
    (run-command wm #'move-up)
    (is (equal '(share-h () a y (share-v () x :embed)) (host-form wm)))
    (is (equal '(share-v () (share-h () x y) z) (home-form wm)))))

(test a-new-window-joins-the-home-of-the-embed-the-focus-is-in
  (flet ((opened (wm)
           (run-command wm #'place-in-cell wm (wm-seat wm) '(z) (cell-of wm)
                        :follow t)))
    (let ((wm (host-wm :home '(share-v () x y) :focus '(a x)))
          (*new-window-policy* :after-focused))
      (opened wm)
      (is (equal '(share-v () x z y) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm)))
      (is (eq 'z (keyboard-focus (wm-seat wm) wm)) "and takes the focus, in the host"))
    (let ((wm (host-wm :home '(share-v () x y) :focus '(a x))))
      (run-command wm #'split-right)
      (opened wm)
      (is (equal '(share-v () (share-h () x z) y) (home-form wm)) "where split-right says"))))

(test a-window-pasted-in-an-embed-joins-its-home
  "As a new window does: cut, it changes context, and copied, the host's own tile stays."
  (with-drag-session
    (loop for (take host shown-in) in `((,#'cut-windows (share-h () b :embed) :home)
                                        (,#'copy-windows (share-h () a b :embed) :host))
          do (let ((wm (drawn-host-wm :home '(share-v () x y)))
                   (*new-window-policy* :after-focused))
               (run-command wm #'focus-window (called wm 'a))
               (command-warnings wm take)
               (run-command wm #'focus-window (called wm 'x))
               (is (null (command-warnings wm #'paste-windows)))
               (is (equal '(share-v () x a y) (home-form wm)) "~S" shown-in)
               (is (equal host (host-form wm)) "~S" shown-in)
               (is (equal '(a) (keyboards wm)) "~S" shown-in)))))

(test a-window-pasted-beside-an-embed-stays-in-the-host
  (with-drag-session
    (let ((wm (drawn-host-wm :home '(share-v () x y)))
          (*new-window-policy* :after-focused))
      (run-command wm #'focus-window (called wm 'a))
      (command-warnings wm #'cut-windows)
      (run-command wm #'focus-window (called wm 'b))
      (run-command wm #'paste-windows)
      (is (equal '(share-h () b a :embed) (host-form wm)))
      (is (equal '(share-v () x y) (home-form wm))))))

(test a-zoom-in-an-embed-is-marked-at-home
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(a y))))
      (flet ((fullscreen-p ()
               (getf (child-marks (tree-child (cell-tree (home-cell wm)) (called wm 'y)))
                     :fullscreen)))
        (run-command wm #'toggle-fullscreen)
        (is (eq :on (fullscreen-p)))
        (run-command wm #'toggle-fullscreen)
        (is (not (eq :on (fullscreen-p))))))))

(test a-window-of-an-embed-floats-in-the-host
  "Attached there, and kept in the home (RFC-003, R4)."
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(a y))))
      (run-command wm #'toggle-floating)
      (is (equal '(y) (floating-proxies wm)))
      (is (equal '(tabbed () x y) (home-form wm)))
      (is (equal '(y) (keyboards wm))))))

(defun embed-in-run (wm)
  "WM, a HOST-WM with the focus on the tile before its embed, with a run of the two
selected."
  (run-command wm #'start-span)
  (run-command wm #'span-forward)
  wm)

(test no-embed-floats
  "Neither selected whole nor in a container or a run: a float shows no embed."
  (with-drag-session
    (flet ((refused (wm)
             (let ((before (list (host-form wm) (home-form wm))))
               (is (= 1 (length (command-warnings wm #'toggle-floating))))
               (is (null (floating-proxies wm)))
               (is (equal before (list (host-form wm) (home-form wm)))))))
      (refused (whole-embed-selected (drawn-host-wm :focus '(a y))))
      (refused (select-up (drawn-host-wm :focus '(y a)) 1))
      (refused (embed-in-run (drawn-host-wm :focus '(y b)))))))

;;; Leaving

(test a-window-detached-in-an-embed-leaves-the-home
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(a y))))
      (command-warnings wm #'detach-window)
      (is (equal '(tabbed () x) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm)))
      (is (equal '(a) (keyboards wm)) "the keyboard is not left on it"))))

(test a-whole-embed-detached-leaves-the-host-alone
  (with-drag-session
    (let ((wm (whole-embed-selected (drawn-host-wm :focus '(a y)))))
      (is (null (command-warnings wm #'detach-window)) "no window is left in no context")
      (is (equal '(tabbed () x y) (home-form wm)))
      (is (equal '(share-h () a b) (host-form wm))))))

(test a-window-moved-to-a-context-from-an-embed-leaves-the-home
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(a y)))
          (*new-window-policy* :first))
      (run-command wm #'move-to-context (current-context wm))
      (is (equal '(tabbed () x) (home-form wm)))
      (is (equal '(share-h () y a b :embed) (host-form wm))))))

(test a-container-moved-to-a-context-from-an-embed-leaves-the-home
  (with-drag-session
    (let ((wm (select-up (drawn-host-wm :home '(share-v () (tabbed () x y) z) :focus '(a y))
                         1)))
      (run-command wm #'move-to-context (current-context wm))
      (is (equal '(share-v () z) (home-form wm)))
      (is (equal '((tabbed () x y))
                 (remove-if #'atom (cddr (host-form wm))))))))

(test a-run-of-all-a-homes-items-changes-context
  "Unlike the root that holds them: its first item is a container here."
  (with-drag-session
    (let ((wm (select-up (drawn-host-wm :home '(share-v () (tabbed () x y) z) :focus '(a y))
                         1))
          (*new-window-policy* :first))
      (run-command wm #'start-span)
      (run-command wm #'span-forward)
      (run-command wm #'move-to-context (current-context wm))
      (is (equal '(share-v ()) (home-form wm)))
      (is (equal '(share-h () (tabbed () x y) z a b :embed) (host-form wm))))))

(test a-window-carried-from-an-embed-leaves-the-home-and-keeps-the-focus
  (with-drag-session
    (let* ((wm (drawn-host-wm :focus '(a y)))
           (host (current-context wm)))
      (run-command wm #'swap-contexts wm host (find-context wm "home"))
      (run-command wm #'carry-to-next-context)
      (is (not (eq host (current-context wm))))
      (is (equal '(y) (keyboards wm)))
      (is (equal '(tabbed () x) (home-form wm)))
      (is (equal '(share-h () a b :embed) (stored-form-by-name (cell-of wm host)))))))

(test a-whole-embed-changes-no-context
  "As a context's root does not."
  (with-drag-session
    (let ((wm (whole-embed-selected (drawn-host-wm :focus '(a y)))))
      (run-command wm #'move-to-next-context)
      (is (equal '(tabbed () x y) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm))))))

(test a-container-that-changes-context-leaves-its-embed-behind
  (with-drag-session
    (let* ((wm (drawn-host-wm :tree '(share-h () z (share-v () a b)) :focus '(z a)))
           (host (presented-cell wm))
           (leaf (first (tree-embeds (cell-tree host)))))
      (edit-tree host (lambda (tree)
                        (tree-insert (tree-remove-windows tree (list leaf))
                                     leaf (list :after (called wm 'b)))))
      (select-up wm 1)
      (run-command wm #'move-to-context (find-context wm "home"))
      (is (equal '(share-h () z :embed) (host-form wm)))
      (is (equal '(tabbed () x y (share-v () a b)) (home-form wm))))))

(test a-run-that-changes-context-leaves-its-embed-behind
  (with-drag-session
    (let ((wm (embed-in-run (drawn-host-wm :focus '(y b) :second '(share-h () z)))))
      (run-command wm #'move-to-context (find-context wm "second"))
      (is (equal '(share-h () a :embed :embed) (host-form wm)))
      (is (equal '(share-h () z b) (home-form wm "second"))))))

(defun embed-in-container-wm (&rest items)
  "A WM restored from a file, with the focus on a: the current context tiles b beside a
tabbed container, ktb, that holds a, ITEMS (see CHILDREN-NAMED) and an embed of the context
\"home\", which tiles x; and the context \"there\" tiles y."
  (values
   (restored-wm
    (saved-state-named
     (list (context-literal
            :id "cxa" :ordinal 1
            :tree (container-literal
                   "ka2" (list "b" (container-literal
                                    "ktb" `("a" ,@items ((:embed "cxh")))
                                    :rule '("ORRERY.MODEL" "TABBED")))))
           (context-literal :id "cxh" :ordinal 2 :name "home"
                            :tree (container-literal "kb2" '("x")))
           (context-literal :id "cxt" :ordinal 3 :name "there"
                            :tree (container-literal "kc2" '("y"))))
     '("a" "b" "c" "d" "x" "y") :focus '(("cxa" . "a")))
    '("a" "b" "c" "d" "x" "y"))))

(test a-container-that-changes-context-without-its-embed-outlives-a-restart
  "Every window and the embed are where they were left (ISS-092)."
  (with-manage-config
    (let* ((wm (select-up (embed-in-container-wm "c" "d") 1))
           (host (presented-cell wm)))
      (is (null (command-warnings wm #'move-to-context "there")))
      (is (= 1 (length (cell-windows host))))
      (is (= 1 (length (tree-embeds (cell-tree host)))))
      (is (= 4 (length (cell-windows (home-cell wm "there")))))
      (is (null (nth-value 2 (round-trip (state-snapshot wm)))) "the file is refused")
      (multiple-value-bind (again windows) (restarted wm)
        (is (equal (cell-forms wm (wm-windows wm)) (cell-forms again windows)))))))

(test what-moves-without-its-embed-has-a-new-id-and-what-it-holds-whole-keeps-its-own
  (with-manage-config
    (let ((wm (select-up (embed-in-container-wm (container-literal "kcd" '("c" "d"))) 1)))
      (flet ((ids (cell)
               (mapcar #'container-id (tree-containers (cell-tree cell)))))
        (run-command wm #'move-to-context "there")
        (is (equal '("ka2" "ktb") (ids (presented-cell wm))))
        (destructuring-bind (root moved inner) (ids (home-cell wm "there"))
          (is (equal '("kc2" "kcd") (list root inner)))
          (is (not (equal "ktb" moved))))))))

(test a-pinned-window-of-an-embed-leaves-the-home
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(a y))))
      (run-command wm #'pin)
      (is (equal '(tabbed () x) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm))))))

(test a-container-sent-from-an-embed-leaves-its-home
  "As one float, in a box lifted from the home's own plan, with y, which the host tiles
itself and the embed does not show; the host keeps its embed."
  (with-drag-session
    (let* ((wm (hiding-pins
                (select-up (drawn-host-wm :tree '(share-h () a y)
                                          :home '(share-v () (tabbed () x y) z)
                                          :focus '(a x))
                           1)))
           (container (child-item (first (container-children (cell-tree (home-cell wm))))))
           (box (lift-box wm (home-cell wm) (list container))))
      (is (equal '(x) (mapcar #'window-proxy
                              (run-command wm #'orrery.commands::selected-run-windows)))
          "fixture: the embed shows y")
      (is-false (equal (rect-form box)
                       (rect-form (lift-box wm (presented-cell wm) (list (called wm 'x)))))
                "fixture: the host's plan gives the same box")
      (multiple-value-bind (warnings answer) (warnings-from (lambda () (run-command wm #'pin)))
        (is (null warnings) "said ~S" warnings)
        (is (eq :moved answer) "answered ~S" answer))
      (is (equal '(((tabbed () x y))) (context-floats wm (pinned-context wm))))
      (is (equal (rect-form box)
                 (floating-box-form wm (pinned-context wm) (called wm 'x)))
          "the box is not the home's")
      (is (equal '(share-v () z) (home-form wm)))
      (is (equal '(share-h () a y :embed) (host-form wm)))
      (is-true (tier-shown-p :pinned wm)))))

(test a-run-sent-from-an-embed-leaves-its-home
  (with-drag-session
    (let* ((wm (hiding-pins (drawn-host-wm :home '(share-v () x y z) :focus '(a x))))
           (run (list (called wm 'x) (called wm 'y)))
           (box (lift-box wm (home-cell wm) run)))
      (run-command wm #'start-span)
      (run-command wm #'span-forward)
      (is (equal run (run-command wm #'orrery.commands::selected-run-windows))
          "fixture: the run")
      (is (equal '(() :moved)
                 (multiple-value-list (warnings-from (lambda () (run-command wm #'pin))))))
      (is (equal '(((share-v () x y))) (context-floats wm (pinned-context wm))))
      (is (equal (rect-form box)
                 (floating-box-form wm (pinned-context wm) (called wm 'x)))
          "the box is not the home's")
      (is (equal '(share-v () z) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm))))))

(test a-whole-embed-sends-nothing
  (with-drag-session
    (let* ((wm (hiding-pins (whole-embed-selected (drawn-host-wm :focus '(a y))))))
      (let ((before (list (stored-state wm) (context-state wm))))
        (multiple-value-bind (warnings answer)
            (warnings-from (lambda () (run-command wm #'pin)))
          (is (null warnings))
          (is (null answer)))
        (is-true (equal before (list (stored-state wm) (context-state wm)))))
      (is (equal '(tabbed () x y) (home-form wm)))
      (is (equal '(share-h () a b :embed) (host-form wm)))
      (is-false (tier-shown-p :pinned wm)))))

(test an-item-with-an-embed-is-sent-only-when-nothing-must-float
  ;; each row: how the host is made, its form once the item has gone, and the windows of the
  ;; item, which the pins then hold. The embed shows x and y, which are none of them.
  (with-drag-session
    (flet ((run-wm ()
             (embed-in-run (drawn-host-wm :focus '(y b))))
           (container-wm ()
             (let* ((wm (drawn-host-wm :tree '(share-h () z (share-v () a b))
                                       :focus '(z a)))
                    (host (presented-cell wm))
                    (leaf (first (tree-embeds (cell-tree host)))))
               (edit-tree host (lambda (tree)
                                 (tree-insert (tree-remove-windows tree (list leaf))
                                              leaf (list :after (called wm 'b)))))
               (select-up wm 1))))
      (loop for (label make left windows) in `(("a run" ,#'run-wm (share-h () a :embed) (b))
                                               ("a container" ,#'container-wm
                                                (share-h () z :embed) (a b)))
            do (let ((wm (hiding-pins (funcall make))))
                 (is-refused-whole wm "orrery: a float shows no embed; nothing moved."
                                   (lambda () (run-command wm #'pin)) label)
                 (is-false (floating-proxies wm) "~A: floated" label)
                 (let ((wm (hiding-pins (funcall make))))
                   (add-floats (pinned-cell wm)
                               (apply #'floats-in-box
                                      (mapcar (lambda (name) (called wm name)) windows)))
                   (multiple-value-bind (warnings answer)
                       (warnings-from (lambda () (run-command wm #'pin)))
                     (is (null warnings) "~A: said ~S" label warnings)
                     (is (eq :detached answer) "~A: answered ~S" label answer))
                   (is (equal left (host-form wm)) "~A: the host" label)
                   (is (equal '(tabbed () x y) (home-form wm)) "~A: the home" label)
                   (is-true (tier-shown-p :pinned wm) "~A: pins" label)))))))

(test detach-minimised-takes-an-embeds-from-the-home
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(y x a))))
      (dolist (name '(x b))
        (run-command wm #'minimise-item wm (presented-cell wm) (called wm name)))
      (is (= 2 (length (command-warnings wm #'detach-minimised))) "one for each context")
      (is (equal '(tabbed () y) (home-form wm)))
      (is (equal '(share-h () a :embed) (host-form wm))))))

(test detach-minimised-leaves-the-home-a-window-the-host-held-itself
  (with-drag-session
    (let ((wm (drawn-host-wm :tree '(share-h () a y) :focus '(y a))))
      (run-command wm #'minimise-item wm (home-cell wm) (called wm 'x))
      (run-command wm #'minimise-item wm (home-cell wm) (called wm 'y))
      (run-command wm #'minimise-item wm (presented-cell wm) (called wm 'y))
      (command-warnings wm #'detach-minimised)
      (is (equal '(share-h () a :embed) (host-form wm)))
      (is (equal '(tabbed () (:minimised y)) (home-form wm)) "x was shown here, y was not"))))

;;; Drags. With an embed of (share-v () x y), DRAWN-HOST-WM's a, b and embed are thirds
;;; that meet at x 267 and 533. In the last, the name bar ends at y 20, and x and y, under
;;; titles of their own, meet at y 310.

(defun stacked-embed-wm (&rest options)
  (apply #'drawn-host-wm :home '(share-v () x y) options))

(defun embed-dragged (wm from to &key (command #'drag-under-pointer) alt-p)
  "What a drag leaves in WM, (host home operation): the forms of its host and home after its
seat presses at FROM, (x . y), to run COMMAND, goes to TO, with Alt held when ALT-P, and
lets go there, and the operation that was proposed."
  (let ((seat (wm-seat wm))
        (operation nil))
    (manage-after-posting wm (pressing seat from command))
    (when alt-p (holding-alt seat))
    (manage-after-posting wm (drag-step-to seat to))
    (let ((drag (seat-drag seat)))
      (when (and (drag-p drag) (drag-proposal drag))
        (is (drag-hint drag) "a proposal has an outline")
        (setf operation (proposal-operation (drag-proposal drag)))))
    (manage-after-posting wm (lambda () (drag-finish seat)))
    (list (host-form wm) (home-form wm) operation)))

(defun grab-embed-bar (wm)
  "Press the name bar of WM's embed; return the drag that starts."
  (let ((plan (cell-plan (presented-cell wm))))
    (press-bar wm (find-if #'embedded-p (mapcar #'container-entry-container
                                                (plan-containers plan)))
               1000)
    (seat-drag (wm-seat wm))))

(defparameter *on-embedded-x* '(700 . 200))

(test a-window-dropped-within-its-embed-moves-in-the-home
  (with-titled-drag-session
    (loop for (to alt-p home operation) in '(((640 . 570) nil (share-v () y x) :beside)
                                             ((640 . 450) t (share-v () y x) :swap)
                                             ((540 . 450) t (share-v () y x) :swap)
                                             ((640 . 320) nil (share-v () (tabbed () y x)) :join))
          do (is (equal (list '(share-h () a b :embed) home operation)
                        (embed-dragged (stacked-embed-wm) *on-embedded-x* to :alt-p alt-p))
                 "~S" to))))

(test a-drop-within-an-embed-lands-where-its-outline-was
  (with-titled-drag-session
    (let* ((wm (stacked-embed-wm))
           (seat (wm-seat wm)))
      (manage-after-posting wm (pressing seat *on-embedded-x*))
      (manage-after-posting wm (drag-step-to seat '(640 . 570)))
      (let ((hint (drag-hint (seat-drag seat))))
        (manage-after-posting wm (lambda () (drag-finish seat)))
        (let ((plan (cell-plan (presented-cell wm))))
          (is (equal (rect-form hint)
                     (rect-form (orrery.model::shown-item-rect
                                 plan (placed-bars plan) (called wm 'x))))))))))

(test a-window-dropped-out-of-an-embed-is-attached-in-the-host
  "Where it was dropped, and the home keeps it (RFC-003 section 2.7). The embed's own edge,
by another of its windows, is out."
  (with-titled-drag-session
    (loop for (to host operation)
            in '(((50 . 290) (share-h () x a b :embed) :beside)
                 ((130 . 10) (share-h () (tabbed () a x) b :embed) :join)
                 ((640 . 590) (share-h () a b (share-v () :embed x)) :band)
                 ((540 . 450) (share-h () a b x :embed) :band))
          do (let* ((wm (stacked-embed-wm))
                    (home (cell-tree (home-cell wm))))
               (is (equal (list host '(share-v () x y) operation)
                          (embed-dragged wm *on-embedded-x* to))
                   "~S" to)
               (is (eq home (cell-tree (home-cell wm))) "~S" to)
               (is (equal '(x) (keyboards wm)) "~S" to)))))

(test the-last-window-of-an-embed-dropped-out-leaves-the-embed-in-place
  (with-titled-drag-session
    (is (equal '((share-h () x a b :embed) (share-v () x) :beside)
               (embed-dragged (drawn-host-wm :home '(share-v () x)) *on-embedded-x*
                              '(50 . 290))))))

(test a-window-dragged-out-of-an-embed-to-float-is-attached-in-the-host
  "As TOGGLE-FLOATING does (RFC-003, R4)."
  (with-titled-drag-session
    (let* ((wm (stacked-embed-wm))
           (seat (wm-seat wm)))
      (manage-after-posting wm (pressing seat *on-embedded-x*))
      (setf (seat-drag seat) (drag-flipped (seat-drag seat)))
      (manage-after-posting wm (drag-step-to seat '(300 . 300)))
      (is (drag-hint (seat-drag seat)))
      (manage-after-posting wm (lambda () (drag-finish seat)))
      (is (equal '(x) (floating-proxies wm)))
      (is (equal '(share-h () a b :embed) (host-form wm)))
      (is (equal '(share-v () x y) (home-form wm))))))

(test a-container-in-an-embed-is-not-dragged-out
  "Its id is the home's."
  (with-titled-drag-session
    (let* ((wm (drawn-host-wm :home '(tabbed () (share-v () x y) z)))
           (seat (wm-seat wm))
           (inner (child-item (first (container-children (cell-tree (home-cell wm)))))))
      (press-bar wm inner 1000)
      (is (drag-p (seat-drag seat)))
      (manage-after-posting wm (drag-step-to seat '(50 . 290)))
      (is (null (drag-proposal (seat-drag seat))))
      (manage-after-posting wm (lambda () (drag-finish seat)))
      (is (equal '(share-h () a b :embed) (host-form wm))))))

;; (640 . 570) is under the middle of y, clear of the band at the embed's edge.

(test a-tile-dropped-into-an-embed-joins-the-home-and-leaves-the-host
  (with-titled-drag-session
    (loop for (to home operation)
            in '(((640 . 570) (share-v () x y a) :beside)
                 ((640 . 30) (share-v () (tabbed () x a) y) :join))
          do (let ((wm (stacked-embed-wm)))
               (is (equal (list '(share-h () b :embed) home operation)
                          (embed-dragged wm '(50 . 290) to))
                   "~S" to)
               (is (equal '(a) (keyboards wm)) "~S" to)))))

(test a-tile-the-home-tiles-too-goes-where-it-is-dropped
  "It shows there once the host gives up its own (RFC-003 section 2.7)."
  (with-titled-drag-session
    (is (equal '((share-h () b :embed) (share-v () x y a) :beside)
               (embed-dragged (drawn-host-wm :home '(share-v () a x y))
                              '(50 . 290) '(640 . 570))))))

(test a-tile-the-home-floats-is-not-dropped-into-its-embed
  "It would show nowhere in the host (RFC-003 section 2.7)."
  (with-titled-drag-session
    (let* ((wm (stacked-embed-wm))
           (home (home-cell wm)))
      (add-floating home (child (called wm 'a) 1 '() nil (rect 1/4 1/4 1/2 1/2)))
      (is (equal '((share-h () a b :embed) (share-v () x y) nil)
                 (embed-dragged wm '(50 . 290) '(640 . 570))))
      (is (= 1 (length (cell-floating home)))))))

(test a-container-dropped-into-an-embed-keeps-its-layout
  (with-titled-drag-session
    (flet ((after-dropping-the-tabs (home)
             (let* ((wm (drawn-host-wm :tree '(share-h () (tabbed () (share-v () a z) b))
                                       :home home :focus '(a)))
                    (seat (wm-seat wm)))
               (press-bar wm (group-of wm 'a) 1000)
               (manage-after-posting wm (drag-step-to seat '(640 . 570)))
               (manage-after-posting wm (lambda () (drag-finish seat)))
               (list (host-form wm) (home-form wm)))))
      (is (equal '((share-h () (tabbed () b) :embed) (share-v () x y (share-v () a z)))
                 (after-dropping-the-tabs '(share-v () x y))))
      (is (equal '((share-h () (tabbed () (share-v () a z) b) :embed) (share-v () x y z))
                 (after-dropping-the-tabs '(share-v () x y z)))
          "not with a window the home holds"))))

(test a-drop-on-the-name-of-an-embed-makes-tabs-of-the-two
  (with-titled-drag-session
    (loop for (from host) in `(((50 . 290) (share-h () b (tabbed () :embed a)))
                               (,*on-embedded-x* (share-h () a b (tabbed () :embed x))))
          do (is (equal (list host '(share-v () x y) :join)
                        (embed-dragged (stacked-embed-wm) from '(640 . 10)))
                 "~S" from))))

(test nothing-swaps-across-the-edge-of-an-embed
  (with-titled-drag-session
    (loop for (from to) in `((,*on-embedded-x* (50 . 290)) ((50 . 290) (640 . 450)))
          do (is (equal '((share-h () a b :embed) (share-v () x y) nil)
                        (embed-dragged (stacked-embed-wm) from to :alt-p t))
                 "~S" from))))

;; With a and two embeds, the thirds are a, "home" and "second": the first embed's middle is
;; x 400, the second's 667.

(defun two-embeds-wm (&rest options)
  (apply #'drawn-host-wm
         (append options '(:tree (share-h () a) :home (share-v () x y) :second (share-v () z)
                           :focus (a)))))

(defun dragged-between-embeds (wm from to)
  "What EMBED-DRAGGED gives for WM, a TWO-EMBEDS-WM, with the form of its second home:
\(host home second operation)."
  (destructuring-bind (host home operation) (embed-dragged wm from to)
    (list host home (home-form wm "second") operation)))

(test a-window-dropped-in-another-embed-moves-to-its-home
  "Where it is dropped, the first home giving it up, and the keyboard stays on it."
  (with-titled-drag-session
    (loop for (from to window home second operation)
            in '(((400 . 200) (667 . 570) x (share-v () y) (share-v () z x) :beside)
                 ((400 . 200) (667 . 30) x (share-v () y) (share-v () (tabbed () z x)) :join)
                 ((667 . 300) (400 . 570) z (share-v () x y z) (share-v ()) :beside))
          do (let ((wm (two-embeds-wm)))
               (is (equal (list '(share-h () a :embed :embed) home second operation)
                          (dragged-between-embeds wm from to))
                   "~S" to)
               (is (equal (list window) (keyboards wm)) "~S" to)
               (is (member window (mapcar #'window-proxy (shown-plan-windows wm))) "~S" to)))))

(test a-window-dropped-at-the-edge-of-another-embed-is-attached-in-the-host
  (with-titled-drag-session
    (is (equal '((share-h () a :embed :embed x) (share-v () x y) (share-v () z) :band)
               (dragged-between-embeds (two-embeds-wm) '(400 . 200) '(795 . 450))))))

(test a-window-both-homes-tile-goes-where-it-is-dropped
  (with-titled-drag-session
    (is (equal '((share-h () a :embed :embed) (share-v () y) (share-v () z x) :beside)
               (dragged-between-embeds (two-embeds-wm :second '(share-v () x z))
                                       '(400 . 200) '(667 . 570))))))

(test a-window-the-second-home-floats-is-not-dropped-in-its-embed
  "It would show nowhere in the host (RFC-003 section 2.7)."
  (with-titled-drag-session
    (let ((wm (two-embeds-wm)))
      (add-floating (home-cell wm "second")
                    (child (called wm 'x) 1 '() nil (rect 1/4 1/4 1/2 1/2)))
      (is (equal '((share-h () a :embed :embed) (share-v () x y) (share-v () z) nil)
                 (dragged-between-embeds wm '(400 . 200) '(667 . 570)))))))

(test a-container-is-not-dragged-to-another-embed
  (with-titled-drag-session
    (let* ((wm (two-embeds-wm :home '(tabbed () (share-v () x y) z) :second '(share-v () b)))
           (seat (wm-seat wm)))
      (press-bar wm (child-item (first (container-children (cell-tree (home-cell wm))))) 1000)
      (is (drag-p (seat-drag seat)))
      (manage-after-posting wm (drag-step-to seat '(667 . 570)))
      (is (null (drag-proposal (seat-drag seat)))))))

(test a-window-dragged-away-is-forgotten-where-it-is-no-longer-shown
  "Its insertion hint goes with it; the host, which shows it still, remembers it."
  (with-titled-drag-session
    (flet ((remembered-p (wm window cell)
             (member window (orrery.wm::history-windows
                             (orrery.wm::seat-stored-history (wm-seat wm)) cell))))
      (let* ((wm (two-embeds-wm))
             (x (called wm 'x))
             (home (home-cell wm)))
        (orrery.wm::remember-window (wm-seat wm) home x)
        (set-hint home x :bottom)
        (dragged-between-embeds wm '(400 . 200) '(667 . 570))
        (is (null (cell-hint home)))
        (is (not (remembered-p wm x home)))
        (is (remembered-p wm x (presented-cell wm))))
      (let* ((wm (two-embeds-wm))
             (host (presented-cell wm)))
        (set-hint host (called wm 'a) :bottom)
        (dragged-between-embeds wm '(50 . 290) '(667 . 570))
        (is (null (cell-hint host)) "dragged in from the host's own tiles")
        (is (remembered-p wm (called wm 'a) host))))))

(test an-unnamed-home-goes-with-its-last-window
  "And its embed, as when the window is detached there."
  (with-titled-drag-session
    (let ((wm (two-embeds-wm)))
      (name-context wm (find-context wm "second") nil)
      (embed-dragged wm '(667 . 300) '(400 . 570))
      (is (equal '(share-h () a :embed) (host-form wm)))
      (is (equal '(share-v () x y z) (home-form wm))))))

(test an-embed-does-not-float-by-a-drag
  (with-titled-drag-session
    (let* ((wm (stacked-embed-wm))
           (seat (wm-seat wm)))
      (setf (seat-drag seat) (drag-flipped (grab-embed-bar wm)))
      (manage-after-posting wm (drag-step-to seat '(300 . 300)))
      (is (null (drag-proposal (seat-drag seat))))
      (manage-after-posting wm (lambda () (drag-finish seat)))
      (is (null (floating-proxies wm)))
      (is (equal '(share-h () a b :embed) (host-form wm))))))

(test an-embed-dragged-by-its-name-moves-in-the-host
  (with-titled-drag-session
    (loop for (to alt-p host) in '(((20 . 290) nil (share-h () :embed a b))
                                   ((130 . 290) t (share-h () :embed b a)))
          do (let* ((wm (stacked-embed-wm))
                    (seat (wm-seat wm)))
               (is (drag-p (grab-embed-bar wm)))
               (when alt-p (holding-alt seat))
               (manage-after-posting wm (drag-step-to seat to))
               (manage-after-posting wm (lambda () (drag-finish seat)))
               (is (equal host (host-form wm)) "~S" to)
               (is (equal '(share-v () x y) (home-form wm)))))))

(test a-tile-dropped-at-the-edge-of-an-embed-lands-beside-it
  (with-titled-drag-session
    (is (equal '((share-h () b :embed a) (share-v () x y) :band)
               (embed-dragged (stacked-embed-wm) '(50 . 290) '(795 . 450))))))

(test a-resize-drag-writes-the-tree-whose-container-moves
  (with-titled-drag-session
    (with-minimum-share
      (loop for (from to host-p home-p) in '(((640 . 340) (640 . 400) nil t)
                                             ((540 . 450) (500 . 450) t nil)
                                             ((540 . 340) (500 . 400) t t)
                                             ((240 . 290) (300 . 290) t nil))
            do (let* ((wm (stacked-embed-wm))
                      (host (cell-tree (presented-cell wm)))
                      (home (cell-tree (home-cell wm)))
                      (seat (wm-seat wm)))
                 (manage-after-posting wm (pressing seat from #'drag-resize))
                 (dotimes (step 2)
                   (manage-after-posting wm (drag-step-to seat to))
                   (is (drag-p (seat-drag seat)) "~S still runs" from))
                 (is (eq host-p (not (eq host (cell-tree (presented-cell wm))))) "~S" from)
                 (is (eq home-p (not (eq home (cell-tree (home-cell wm))))) "~S" from)
                 (is (equal '(share-h a b :embed)
                            (remove nil (mapcar (lambda (part) (if (consp part) (first part) part))
                                                (host-form wm))))))))))

(test a-resize-in-an-embed-ends-when-the-home-is-edited
  (with-titled-drag-session
    (let* ((wm (stacked-embed-wm))
           (seat (wm-seat wm)))
      (manage-after-posting wm (pressing seat '(640 . 340) #'drag-resize))
      (is (drag-p (seat-drag seat)))
      (manage-after-posting wm (lambda () (edit-tree (home-cell wm) #'container-mirrored)))
      (is (not (drag-p (seat-drag seat)))))))

(test a-click-on-the-name-of-an-embed-is-no-drag
  (with-titled-drag-session
    (let ((wm (stacked-embed-wm)))
      (grab-embed-bar wm)
      (manage-after-posting wm (lambda () (drag-finish (wm-seat wm) 1010)))
      (is (equal '(share-h () a b :embed) (host-form wm)))
      (is (member (first (keyboards wm)) '(x y))))))

;;; Making one

(defun context-copied (wm)
  "WM, whose current context's root SELECT-PARENT can reach in one, with it copied."
  (select-up wm 1)
  (run-command wm #'copy-windows)
  wm)

(defun copied-home-wm (&key (tree '(share-h () a b)) (name "home") (home '(tabbed () x y)))
  "A WM that tiles TREE, where the container of x and y in the context NAME, that tiles
HOME, is copied: by default its root, and so the context."
  (let* ((wm (make-test-wm :tree tree :focus '(b a) :area '(0 0 800 600)
                           :contexts (list (list :tree home :name name
                                                 :focus '(y x)))))
         (host (current-context wm)))
    (switch-to-context wm (second (context-sequence wm)))
    (context-copied wm)
    (switch-to-context wm host)
    wm))

(test paste-embed-shows-the-copied-context-where-a-pasted-window-goes
  (let ((wm (copied-home-wm))
        (*new-window-policy* :after-focused))
    (is (null (command-warnings wm #'paste-embed)))
    (is (equal '(share-h () a :embed b) (host-form wm)))
    (is (equal '(a x y b) (shown-plan-windows wm)))
    (is (equal '(tabbed () x y) (home-form wm)))))

(test a-copied-embed-is-an-embed-of-the-same-home
  (let ((wm (host-wm :focus '(a y) :contexts '((:tree (share-h () c) :name "other"
                                                :focus (c))))))
    (context-copied wm)
    (switch-to-context wm (find-context wm "other"))
    (run-command wm #'paste-embed)
    (is (equal '(c x y) (shown-plan-windows wm)))))

(test cut-windows-and-paste-embed-move-an-embed
  (let ((wm (whole-embed-selected (host-wm :focus '(a y))))
        (*new-window-policy* :first))
    (run-command wm #'cut-windows)
    (is (equal '(share-h () a b) (host-form wm)))
    (run-command wm #'paste-embed)
    (is (equal '(share-h () :embed a b) (host-form wm)))
    (is (equal '(tabbed () x y) (home-form wm)))))

(test paste-embed-refuses-what-cannot-be-shown
  (flet ((refused (wm why)
           (let ((before (host-form wm)))
             (is (= 1 (length (command-warnings wm #'paste-embed))) "~A" why)
             (is (equal before (host-form wm)) "~A" why))))
    (refused (make-test-wm :tree '(share-h () a b) :focus '(a)) "nothing copied")
    (refused (copied-home-wm :home '(share-h () (tabbed () x y) c))
             "a container, not a context")
    (refused (context-copied (make-test-wm :tree '(share-h () a b) :focus '(a)))
             "the context itself")
    (refused (copied-home-wm :name nil) "a context without a name")
    (let ((wm (copied-home-wm)))
      (run-command wm #'paste-embed)
      (refused wm "one shown here already"))))

(test embed-context-shows-the-context-named-with-nothing-copied
  (let ((wm (make-test-wm :tree '(share-h () a b) :focus '(b a)
                          :contexts '((:tree (tabbed () x y) :name "home" :focus (y x)))))
        (*new-window-policy* :after-focused))
    (is (null (command-warnings wm #'embed-context "home")))
    (is (equal '(share-h () a :embed b) (host-form wm)))
    (is (equal '(tabbed () x y) (home-form wm)))
    (is (= 1 (length (command-warnings wm #'embed-context "home"))) "shown here already")
    (is (= 1 (length (command-warnings wm #'embed-context "nowhere"))) "no such context")
    (is (equal '(share-h () a :embed b) (host-form wm)))))

(test an-embed-that-shows-nothing-is-made-with-a-warning
  (flet ((is-told (home why)
           (let ((wm (make-test-wm :tree '(share-h () a b) :focus '(a)
                                   :contexts (list (list :tree home :name "home"))))
                 (*new-window-policy* :first))
             (is (= 1 (length (command-warnings wm #'embed-context "home"))) "~A" why)
             (is (equal '(share-h () :embed a b) (host-form wm)) "~A" why))))
    (is-told '(share-h () a b) "the host holds every window")
    (is-told '(share-h ()) "the home is empty")))

(test an-embed-that-shows-nothing-is-told-beside-one-that-shows-windows
  (let ((wm (make-test-wm :tree '(share-h () a b) :focus '(a)
                          :contexts '((:tree (tabbed () x y) :name "home")
                                      (:tree (share-h () a b) :name "other")))))
    (is (null (command-warnings wm #'embed-context "home")))
    (is (= 1 (length (command-warnings wm #'embed-context "other"))))))

(test the-contexts-query-says-what-each-context-embeds
  (let* ((wm (query-world))
         (home (first (context-sequence wm))))
    (place-embed wm home)
    (let ((items (served-items wm "contexts")))
      (flet ((embeds-of (context) (field-of items (context-id context) "embeds")))
        (is (equalp (vector (context-id home)) (embeds-of (current-context wm))))
        (is (equalp #() (embeds-of home)) "none is an empty array, not null")))))

;;; Lasting (SL-043 step 4): a restart, and the end of a home

(defun saved-embed-state (&key (home '("cxh" "home")) (windows '("a" "x" "y"))
                               (embedded "cxh") (marks '(:minimised :on)) focus)
  "A saved state of the context cxa, which tiles a beside an embed of EMBEDDED at weight 2
with MARKS, and of HOME, (id name), which tiles x and y; with WINDOWS and FOCUS, as
SAVED-STATE-NAMED takes them."
  (destructuring-bind (id name) home
    (saved-state-named
     (list (context-literal :id "cxa" :ordinal 1
                            :tree (container-literal
                                   "ka2" (list "a" (list (list :embed embedded) :weight 2
                                                         :marks marks))))
           (context-literal :id id :ordinal 2 :name name
                            :tree (container-literal "kb2" '("x" "y"))))
     windows :focus focus)))

(test an-embed-is-restored-with-its-place-in-the-host
  (let* ((wm (restored-wm (saved-embed-state) '("a" "x" "y")))
         (child (second (container-children (cell-tree (presented-cell wm))))))
    (is (embed-p (child-item child)))
    (is (= 2 (child-weight child)))
    (is-true (minimised-p child))
    (is (= 3 (length (held-windows wm (presented-cell wm)))) "and shows its home")))

(test an-embed-of-a-home-whose-windows-closed-is-restored
  (let ((wm (restored-wm (saved-embed-state) '("a"))))
    (is (= 1 (length (tree-embeds (cell-tree (presented-cell wm))))))))

(test a-saved-embed-whose-home-is-gone-is-dropped
  (let ((wm (restored-wm (saved-embed-state :home '("cxj" "other")) '("a" "x" "y"))))
    (is (null (tree-embeds (cell-tree (presented-cell wm)))))
    (is (= 1 (length (cell-windows (presented-cell wm)))) "and the rest stands")))

(test a-saved-embed-of-the-context-itself-is-dropped
  (let ((wm (restored-wm (saved-embed-state :embedded "cxa") '("a" "x" "y"))))
    (is (null (tree-embeds (cell-tree (presented-cell wm)))))))

(test the-focus-on-a-window-of-an-embed-is-restored
  (let* ((focus '(("cxa" . "y") ("cxa" . "a") ("cxh" . "x")))
         (wm (restored-wm (saved-embed-state :marks '() :focus focus) '("a" "x" "y"))))
    (is (equal (apply #'focus-literal focus) (focus-pairs wm)))
    (is (equal (list (identifier-named "y") "cxa") (keyboard-place (wm-seat wm) wm)))))

(test the-focus-on-a-window-the-context-does-not-show-is-not-restored
  (let ((wm (restored-wm (saved-embed-state :focus '(("cxh" . "a") ("cxh" . "x")))
                         '("a" "x" "y"))))
    (is (equal (focus-literal '("cxh" . "x")) (focus-pairs wm)))))

(defun other-host-wm ()
  "A HOST-WM with a second host, the context \"other\", which is not current."
  (let ((wm (host-wm :contexts '((:tree (share-h () c) :name "other" :focus (c))))))
    (edit-tree (cell-of wm "other")
               (lambda (tree)
                 (tree-insert tree (embed-of wm "home") :last)))
    wm))

(test closing-a-home-removes-its-embeds-from-every-host
  (let ((wm (other-host-wm)))
    (is (= 1 (length (command-warnings wm #'close-context (find-context wm "home"))))
        "its windows are in no context now")
    (is (equal '(share-h () a b) (host-form wm)))
    (is (equal '(share-h () c)
               (stored-form-by-name (cell-of wm "other"))))))

(test closing-the-home-that-shows-the-focus-returns-it-to-the-host
  (with-drag-session
    (let ((wm (drawn-host-wm :focus '(b a y))))
      (is (equal '(y) (keyboards wm)))
      (command-warnings wm #'close-context (find-context wm "home"))
      (is (equal '(a) (keyboards wm))))))

(test a-home-closed-from-inside-it-leaves-no-embed
  (let ((wm (host-wm)))
    (switch-to-context wm (find-context wm "home"))
    (command-warnings wm #'close-context)
    (is (equal '(share-h () a b) (host-form wm)))))

(test a-home-that-goes-when-it-empties-takes-its-embeds
  "It had a name when it was embedded, and lost it since."
  (let* ((wm (other-host-wm))
         (home (home-cell wm)))
    (run-command wm #'name-context wm (find-context wm "home") nil)
    (is (equal '(share-h () a b :embed) (host-form wm)) "not while it holds a window")
    (cell-remove-windows home '(x y))
    (run-command wm #'orrery.wm::tidy-contexts wm)
    (is (equal '(share-h () a b) (host-form wm)))
    (is (equal '(share-h () c)
               (stored-form-by-name (cell-of wm "other"))))))

(test a-host-that-held-only-an-embed-goes-with-the-home
  "Blank once the embed is gone, as when its last window closes."
  (let* ((wm (host-wm :tree '(share-h ()) :focus '()
                      :contexts '((:tree (share-h () c) :name "other" :focus (c)))))
         (host (current-context wm)))
    (switch-to-context wm (find-context wm "other"))
    (is (member host (context-sequence wm)))
    (command-warnings wm #'close-context (find-context wm "home"))
    (is (not (member host (context-sequence wm))))))

(test a-host-that-held-only-an-embed-goes-when-it-is-detached
  (let* ((wm (host-wm :tree '(share-h ()) :focus '()
                      :contexts '((:tree (share-h () c) :name "other" :focus (c)))))
         (host (current-context wm))
         (cell (cell-of wm host)))
    (switch-to-context wm (find-context wm "other"))
    (run-command wm #'detach-embed wm cell (first (tree-embeds (cell-tree cell))))
    (is (not (member host (context-sequence wm))))
    (is (equal '(tabbed () x y) (home-form wm)))))

;;; The look: a frame clear of every border inside it, and a bar that names the home

(defun embedded-plan (&key (host `(share-h () a (share-v () b c) ,(embed "k" "m")))
                           (home '(share-v () x y)) history (style '()))
  "The plan of HOST, whose embed shows HOME, under BORDERED-STYLE with STYLE."
  (barred-plan (shown-host host home)
               :history history
               :style (apply #'bordered-style style)))

(defun embed-entry (plan)
  "The container entry of PLAN that stands for an embed."
  (find-if #'embedded-p (plan-containers plan) :key #'container-entry-container))

(defun label-in-embeds (item)
  "TITLE-OF a window; of an embed, the id of its home."
  (if (embedded-p item) (embedded-context-id item) (title-of item)))

(defun bar-labels (plan)
  "The texts on the bars of PLAN, in order."
  (loop for bar in (chrome-of-kind :bar (chrome-of plan :label-of #'label-in-embeds))
        append (loop for step in (chrome-item-picture bar)
                     when (eq :text (first step)) collect (second step))))

(defun line-colours (plan focused)
  "The colours of the container lines of PLAN with FOCUSED focused, each once."
  (remove-duplicates
   (mapcan (lambda (item) (step-colours (chrome-item-picture item)))
           (chrome-of-kind :container (chrome-of plan :focused focused
                                                      :label-of #'label-in-embeds)))))

(test an-embed-is-framed-in-its-own-colours
  (let ((plan (embedded-plan :style (list :container-border 1 :embed-border (embed-frame 3)))))
    (loop for (focused . expected) in (list (list 'a *inner-unfocused* *embed-unfocused*)
                                            (list 'b *inner-focused* *embed-unfocused*)
                                            (list 'y *inner-unfocused* *embed-focused*))
          do (is (same-set-p expected (line-colours plan focused)) "~S focused" focused))))

(test an-embed-is-framed-where-no-other-container-is
  (is (equal (list *embed-unfocused*)
             (line-colours (embedded-plan :style (list :container-border nil
                                                       :embed-border (embed-frame 3)))
                           'a))))

(test an-embed-without-a-frame-is-edged-as-any-container
  (dolist (border (list nil (embed-frame 0)))
    (is (equal (list *inner-unfocused*)
               (line-colours (embedded-plan :style (list :container-border 1
                                                         :embed-border border))
                             'a)))))

(test a-frame-is-clear-of-the-borders-inside-it
  "The boxes in it leave room for the frame and for the border drawn outside a box. The
rings beyond that border may reach over the frame."
  (let* ((plan (embedded-plan :home '(share-h () x y)
                              :style (list :embed-border (embed-frame 3)
                                           :outer-border '(:width 4 :reserved-p nil)
                                           :rings (list (make-ring :width 5
                                                                   :reserved-p nil)))))
         (outline (container-entry-outline (embed-entry plan)))
         (style (plan-style plan)))
    (flet ((box (window) (orrery.model::client-box (plan-placement plan window) style)))
      (destructuring-bind (top right bottom left) (orrery.model::rect-edges outline)
        (is (= (+ left 7) (rect-x (box 'x))))
        (is (= (+ top 3 20 4) (rect-y (box 'x))) "below the bar")
        (is (= (- right 7) (second (orrery.model::rect-edges (box 'y)))))
        (is (= (- bottom 7) (third (orrery.model::rect-edges (box 'y)))))))))

(test the-bar-of-a-framed-embed-lies-inside-its-frame
  (dolist (host `((share-h () a ,(embed "k" "m"))
                  (share-h () a (share-v () b ,(embed "k" "m")))))
    (let* ((plan (embedded-plan :host host :style (list :container-border 1
                                                        :embed-border (embed-frame 3))))
           (entry (embed-entry plan))
           (bar (find (container-entry-container entry) (placed-bars plan)
                      :key (lambda (placed) (bar-subject (placed-bar-bar placed))))))
      (destructuring-bind (x y width height) (rect-form (container-entry-outline entry))
        (declare (ignore height))
        (is (equal (list (+ x 3) (+ y 3) (- width 6) 20) (placed-bar-box bar)))))))

(test the-outline-of-a-whole-embed-lies-round-its-frame
  (let* ((plan (embedded-plan :host `(share-h () a ,(embed "k" "m") b)
                              :style (list :embed-border (embed-frame 3) :selection-width 2
                                           :selection-colour #xffffffff
                                           :inner-gap 10)))
         (entry (embed-entry plan))
         (items (orrery.model::selection-outline plan (placed-bars plan)
                                                 (list (container-entry-container entry)))))
    (is (equal (rect-form (orrery.model::grown-rect (container-entry-outline entry) 2))
               (loop for item in items
                     for (nil x y) = (chrome-item-origin item)
                     minimize x into left
                     minimize y into top
                     maximize (+ x (chrome-item-width item)) into right
                     maximize (+ y (chrome-item-height item)) into bottom
                     finally (return (list left top (- right left) (- bottom top))))))))

(test the-outline-of-a-whole-embed-covers-no-bar-beside-it
  (dolist (host `((tabbed () a ,(embed "k" "m") b)
                  (accordion () a ,(embed "k" "m") b)
                  (share-h () a ,(embed "k" "m") b)))
    (let* ((plan (embedded-plan :host host :history '(x a b)
                                :style (list :embed-border (embed-frame 3) :selection-width 2
                                             :selection-colour #xffffffff)))
           (embed (container-entry-container (embed-entry plan)))
           (bars (placed-bars plan))
           (outline (loop for item in (orrery.model::selection-outline
                                       plan bars (list embed))
                          for (nil x y) = (chrome-item-origin item)
                          collect (list x y (chrome-item-width item)
                                        (chrome-item-height item)))))
      (is (= 4 (length outline)))
      (dolist (bar bars)
        (unless (lineage embed (bar-subject (placed-bar-bar bar)))
          (is (notany (lambda (strip) (orrery.model::box-overlap strip (placed-bar-box bar)))
                      outline)
              "~S: the bar at ~S" (first host) (placed-bar-box bar)))))))

(test an-embed-has-a-bar-with-the-name-of-its-home
  (dolist (border (list nil (embed-frame 3)))
    (is (equal '("k") (bar-labels (embedded-plan :style (list :embed-border border)))))))

(test a-bar-of-a-framed-embed-is-of-the-frames-colour
  (let ((plan (embedded-plan :style (list :embed-border (embed-frame 3)))))
    (loop for (focused fill) in `((a ,*embed-unfocused*) (x ,*embed-focused*))
          for (bar) = (chrome-of-kind :bar (chrome-of plan :focused focused
                                                           :label-of #'label-in-embeds))
          do (is (= fill (first (step-colours (chrome-item-picture bar))))))))

(test the-tab-of-a-framed-embed-is-of-the-frames-colours
  "Filled when it is the open tab; else its name alone, so the open one is still told."
  (flet ((tab (focused history)
           (let* ((plan (embedded-plan :host `(tabbed () ,(embed "k" "m") a) :history history
                                       :style (list :embed-border (embed-frame 3)
                                                    :tab-focused '(#x010101ff #x020202ff)
                                                    :tab-active '(#x030303ff #x040404ff)
                                                    :tab-inactive '(#x050505ff #x060606ff))))
                  (style (plan-style plan))
                  (tabs (container-children (plan-tree plan))))
             (orrery.model::tab-colours (first tabs)
                                        (container-entry-active
                                         (first (plan-containers plan)))
                                        style focused))))
    (is (= *embed-focused* (first (tab t '(x a)))))
    (is (= *embed-unfocused* (first (tab nil '(x a)))))
    (is (equal (list #x050505ff *embed-unfocused*) (tab t '(a x))))))

(test an-embed-with-a-bar-already-is-named-there-and-has-no-second
  (dolist (rule '(tabbed accordion))
    (is (equal '("k" "title of a")
               (bar-labels (embedded-plan :host `(,rule () ,(embed "k" "m") a)
                                          :history '(x a)
                                          :style (list :embed-border (embed-frame 3)))))
        "~S" rule)))

(test the-bar-of-an-embed-follows-the-name-of-its-home
  (with-titled-drag-session
    (let* ((*style* (barred-style))
           (wm (drawn-host-wm))
           (home (find-context wm "home")))
      (flet ((named-p (name)
               (loop for item in (desired-chrome-of wm)
                       thereis (find name (chrome-item-picture item)
                                     :test (lambda (name step)
                                             (and (eq :text (first step))
                                                  (equal name (second step))))))))
        (is (named-p "home"))
        (run-command wm #'orrery.wm::name-context wm home "agents")
        (is (named-p "agents"))
        (is (not (named-p "home")))))))

;;; The tree query (ISS-073)

(defun tree-query-wm (tree contexts &rest embedded)
  "NAMED-TREE-WM of TREE and CONTEXTS, focused on its window a, with an embed of each
context named in EMBEDDED."
  (let ((wm (named-tree-wm tree 'a :contexts contexts)))
    (dolist (name embedded wm)
      (place-embed wm (find-context wm name)))))

(defun tree-outline (wm)
  "What the tree query serves of WM's current context, below the context's own item: a
\(depth kind label) an item, the label an embed's name, a container's rule or a window's id."
  (loop for item in (rest (served-items wm "tree"))
        for kind = (item-field item "kind")
        collect (list (item-field item "depth") kind
                      (item-field item (cond ((equal kind "embed") "name")
                                             ((equal kind "container") "rule")
                                             (t "id"))))))

(test the-tree-query-lists-what-an-embed-shows-under-it
  "The embed's item stands for its home's root."
  (is (equal '((0 "container" "share-h") (1 "window" "a")
               (1 "embed" "home") (2 "window" "b") (2 "window" "c"))
             (tree-outline (tree-query-wm '(share-h () a)
                                          '((:name "home" :tree (tabbed () b c)))
                                          "home")))))

(test the-tree-query-lists-a-window-once-as-the-host-shows-it
  (is (equal '((0 "container" "share-h") (1 "window" "a")
               (1 "embed" "home") (2 "window" "b"))
             (tree-outline (tree-query-wm '(share-h () a)
                                          '((:name "home" :tree (tabbed () a b)))
                                          "home")))
      "the host's own is not listed in the embed")
  (is (equal '((0 "container" "share-h") (1 "window" "a")
               (1 "embed" "one") (2 "window" "b")
               (1 "embed" "two") (2 "window" "c"))
             (tree-outline (tree-query-wm '(share-h () a)
                                          '((:name "one" :tree (share-v () b))
                                            (:name "two" :tree (share-v () b c)))
                                          "one" "two")))
      "one that two embeds hold is the first's"))

(test the-tree-query-keeps-the-item-of-an-embed-that-shows-nothing
  (let ((wm (tree-query-wm '(share-h () a) '((:name "home" :tree (share-v () a))) "home")))
    (is (equal '((0 "container" "share-h") (1 "window" "a") (1 "embed" "home"))
               (tree-outline wm))))
  (let ((wm (named-tree-wm '(share-h () a) 'a)))
    (edit-tree (presented-cell wm) (lambda (tree) (tree-insert tree (embed "gone" "m") :last)))
    (is (equal '(1 "embed" null) (first (last (tree-outline wm))))
        "its context is gone")))

(test the-tree-query-names-contexts-and-embeds-alone
  (let ((wm (tree-query-wm '(share-h () a) '((:name "home" :tree (share-v () b))) "home")))
    (setf (context-name (current-context wm)) "host")
    (is (equal '("host" null null "home" null)
               (mapcar (lambda (item) (item-field item "name"))
                       (served-items wm "tree"))))))

;;; An embed names one display's cell

(defun far-embed-wm ()
  "A WM on DP-1 and DP-3 whose DP-1 holds the current context, which embeds the cell of
\"web\" for DP-3, the one place that tiles :W1; DP-3 holds \"other\", and has the keyboard:
(values WM HOST W1)."
  (let* ((w1 (first (adopted-windows :w1)))
         (wm (register-windows
              (make-test-wm :outputs '(("DP-1" (0 0 100 100)) ("DP-3" (100 0 100 100)))
                            :contexts '((:name "web") (:name "other")))
              w1))
         (host (current-context wm)))
    (tile-last (cell-of wm "web" "DP-3") w1)
    (tile-last (cell-of wm host "DP-1") (embed-of wm "web" "DP-3"))
    (hold wm host "DP-1")
    (hold wm "other" "DP-3")
    (use-other-display wm)
    (values wm host w1)))

(test a-jump-to-a-window-an-embed-of-another-display-shows-reaches-it
  (dolist (occupied '(nil t))
    (multiple-value-bind (wm host w1) (far-embed-wm)
      (when occupied
        (let ((o (first (adopted-windows :o))))
          (register-also wm o)
          (tile-last (cell-of wm "other" "DP-3") o)
          (focus-in-order (first (wm-seats wm)) (cell-of wm "other" "DP-3") (list o) wm)))
      (with-manage-config
        (run-command wm #'focus-window w1))
      (is-jumped-to wm "DP-1" host w1 occupied)
      (is (eq (cell-of wm host "DP-1") (showing-cell w1 wm)) "~S" occupied))))

(test what-an-embed-shows-does-not-change-with-the-focused-display
  (multiple-value-bind (wm host w1) (far-embed-wm)
    (let ((cell (cell-of wm host "DP-1")))
      (is (equal (list w1) (held-windows wm cell)) "with the keyboard on DP-3")
      (use-other-display wm)
      (is (equal (list w1) (held-windows wm cell)) "with it on DP-1"))))

(test a-window-leaves-an-embed-while-the-display-of-its-home-has-the-keyboard
  (multiple-value-bind (wm host w1) (far-embed-wm)
    (hold wm "web" "DP-3")
    (let ((near (cell-of wm host "DP-1"))
          (far (cell-of wm "web" "DP-3")))
      (flet ((owners () (list (owned-windows wm near) (owned-windows wm far))))
        (is (equal (list '() (list w1)) (owners)) "DP-3 used last")
        (use-other-display wm)
        (is (equal (list (list w1) '()) (owners)) "DP-1 used last")
        (use-other-display wm)
        (is (equal (list '() (list w1)) (owners)) "and back")))))

(test embed-context-shows-the-cell-of-the-display-its-context-was-last-used-on
  (loop for (last connected shows why)
          in '(("DP-2" t :w2 "a connected one")
               ("DP-2" nil :w1 "one that is not connected")
               (nil t :w1 "none"))
        do (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
             (last-used-on wm web last)
             (unless connected
               (setf (monitor-output (monitor-on wm "DP-2")) nil))
             (run-command wm #'embed-context web)
             (is (equal (list (if (eq shows :w1) w1 w2)) (held-windows wm host))
                 "~A" why))))

(test one-context-embeds-two-cells-of-another
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm :minter (string-minter))
    (last-used-on wm web "DP-1")
    (run-command wm #'embed-context web)
    (last-used-on wm web "DP-2")
    (is (null (command-warnings wm #'embed-context web)))
    (is (equal (list w1 w2) (held-windows wm host)))
    (is (= 2 (length (context-embeds (current-context wm)))) "two homes")
    (is (equalp (vector (context-id web))
                (field-of (served-items wm "contexts")
                          (context-id (current-context wm)) "embeds"))
        "of one context, said once")
    (is-refused-unchanged wm "already shown here" #'embed-context web)))

(test a-home-embedded-in-one-cell-is-embedded-in-another
  (multiple-value-bind (wm host web) (two-cell-web-wm :minter (string-minter))
    (last-used-on wm web "DP-1")
    (run-command wm #'embed-context web)
    (use-other-display wm)
    (is (null (command-warnings wm #'embed-context web)))
    (is (= 1 (length (tree-embeds (cell-tree host)))))
    (is (= 1 (length (tree-embeds (cell-tree (cell-of wm (current-context wm) "DP-2"))))))
    (is (= 1 (length (context-embeds (current-context wm)))) "one home")
    (is (equalp (vector (context-id web))
               (field-of (served-items wm "contexts")
                         (context-id (current-context wm)) "embeds"))
        "and said once")))

(test an-embed-is-refused-for-each-reason-and-changes-nothing
  (multiple-value-bind (wm host web) (two-cell-web-wm)
    (declare (ignore host))
    (let ((current (current-context wm))
          (unnamed (add-context wm)))
      (ensure-pad "pad" wm)
      (dolist (connector '("DP-1" "DP-2"))
        (last-used-on wm current connector)
        (is-refused-unchanged wm "cannot show itself" #'embed-context current))
      (is-refused-unchanged wm "a name" #'embed-context unnamed)
      (is-refused-unchanged wm "draws no tiles" #'embed-context (find-context wm "pad"))
      (run-command wm #'embed-context web)
      (is-refused-unchanged wm "already shown here" #'embed-context web))))

(test embed-context-shows-the-cell-of-the-output-named
  (loop for (output shows) in '(("DP-1" :w1) ("DP-2" :w2) (:next :w2) (:right :w2))
        do (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
             (run-command wm #'embed-context web output)
             (is (equal (list (if (eq shows :w1) w1 w2)) (held-windows wm host))
                 "~S" output))))

(test embed-context-of-an-output-that-is-not-there-is-refused
  (multiple-value-bind (wm host web) (two-cell-web-wm)
    (declare (ignore host))
    (is-refused-unchanged wm "left" #'embed-context web :left)
    (is-refused-unchanged wm "HDMI-9" #'embed-context web "HDMI-9")
    (unplug wm "DP-2")
    (is-refused-unchanged wm "DP-2" #'embed-context web "DP-2")))

(defun copy-root-on (wm context connector)
  "Make WM's display on CONNECTOR hold CONTEXT, select the root of the cell it shows there
and copy it, then leave the keyboard on DP-1 and the display holding nothing."
  (let ((cell (cell-of wm context connector)))
    (hold wm context connector)
    (focus-in-order (first (wm-seats wm)) cell (tree-windows (cell-tree cell)) wm)
    (select-up wm 1)
    (run-command wm #'copy-windows)
    (hold wm nil connector)
    (unless (equal connector "DP-1")
      (use-other-display wm))))

(test paste-embed-shows-the-cell-whose-root-was-copied
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w1))
    (copy-root-on wm web "DP-2")
    (last-used-on wm web "DP-1")
    (run-command wm #'paste-embed)
    (is (equal (list w2) (held-windows wm host)))))

(test a-root-copied-in-an-embed-names-the-display-whose-cell-the-embed-shows
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w1))
    (tile-last host (embed-of wm web "DP-2"))
    (focus-in-order (first (wm-seats wm)) host (list w2) wm)
    (context-copied wm)
    (let ((dest (add-context wm)))
      (switch-to-context wm dest)
      (run-command wm #'paste-embed)
      (is (equal (list w2) (held-windows wm (cell-of wm dest "DP-1")))))))

(test move-window-of-a-window-in-an-embed-leaves-from-the-display-that-shows-it
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w1))
    (tile-last host (embed-of wm web "DP-2"))
    (focus-in-order (first (wm-seats wm)) host (list w2) wm)
    (with-manage-config
      (run-command wm #'move-window w2))
    (is (equal '("DP-1") (holds-on wm (current-context wm) w2)))
    (is (null (holds-on wm web w2)))))

(test two-leaves-are-the-same-window-or-embeds-of-one-home
  (is (same-leaf-p 'w 'w))
  (is (not (same-leaf-p 'w 'x)))
  (is (same-leaf-p (embed "c" "m") (embed "c" "m")))
  (is (not (same-leaf-p (embed "c" "m") (embed "c" "n"))) "another monitor")
  (is (not (same-leaf-p (embed "c" "m") (embed "d" "m"))) "another context")
  (is (not (same-leaf-p (embed "c" "m") 'w)))
  (is (not (same-leaf-p 'w (embed "c" "m")))))

;;; The title

(test the-title-of-an-embed-names-its-display-only-beside-another
  (let* ((w (first (adopted-windows :w)))
         (wm (register-windows (two-monitor-wm :contexts '((:name "home"))) w))
         (leaf (embed-of wm "home" "DP-2"))
         (near (monitor-on wm "DP-1"))
         (far (monitor-on wm "DP-2")))
    (tile-last (cell-of wm "home" "DP-2") w)
    (tile-last (presented-cell wm) leaf)
    (flet ((caption ()
             (orrery.wm::item-caption
              wm (cdr (assoc leaf (cell-shown-embeds wm (presented-cell wm)))))))
      (is (equal "home · DP-2" (caption)) "two connected")
      (setf (monitor-connector far) nil)
      (is (equal "home" (caption)) "a monitor without a connector")
      (setf (monitor-connector far) "DP-2"
            (monitor-output far) nil)
      (is (equal "home" (caption)) "one connected")
      (setf (monitor-output near) nil)
      (is (equal "home" (caption)) "none connected"))))

;;; A container that another display draws

(defun drawn-there (wm cell)
  "What the tiled tier of CELL draws of its containers on WM's display: (values entries
bars), the containers that have an entry and the subjects of its bars that are
containers."
  (store-plans wm)
  (let ((plan (tier-plan (find-if (lambda (tier)
                                    (and (eq cell (tier-cell tier))
                                         (eq :tiled (tier-layer tier))))
                                  (wm-tiers wm)))))
    (values (mapcar #'container-entry-container (plan-containers plan))
            (remove-if-not #'container-p (mapcar #'bar-subject (plan-bars plan))))))

(defmacro with-framed-style (&body body)
  "Run BODY under a style with titles and a framed embed, never the shipped one."
  `(let ((*style* (test-style :title-bars t :bar-height 20
                              :embed-border (embed-frame 3))))
     ,@body))

(defun tabbed-pair-wm ()
  "A WM on DP-1, focused, and DP-2 whose current context tiles :A and a tabbed pair of :W1
and :W2 on DP-1: (values WM NEAR FAR W1 W2), NEAR and FAR its two cells."
  (destructuring-bind (a w1 w2) (adopted-windows :a :w1 :w2)
    (let* ((wm (register-windows
                (two-monitor-wm :tree (list 'share-h nil a (list 'tabbed nil w1 w2)))
                a w1 w2)))
      (values wm (cell-of wm (current-context wm) "DP-1")
              (cell-of wm (current-context wm) "DP-2") w1 w2))))

(defun tabbed-among (containers)
  (find 'tabbed containers :key #'container-rule))

(test a-container-another-display-draws-has-no-bar-or-border-here
  (with-framed-style
    (multiple-value-bind (wm near far w1 w2) (tabbed-pair-wm)
      (tile-last far w1 w2)
      (use-other-display wm)
      (multiple-value-bind (entries bars) (drawn-there wm near)
        (is (null (tabbed-among entries)))
        (is (null (tabbed-among bars)))
        (is (= 1 (length entries)) "the root holds :A, and stands")))))

(test a-container-with-a-window-this-display-owns-is-drawn-whole
  (with-framed-style
    (multiple-value-bind (wm near far w1 w2) (tabbed-pair-wm)
      (tile-last far w1)
      (use-other-display wm)
      (multiple-value-bind (entries bars) (drawn-there wm near)
        (is-true (tabbed-among entries))
        (is (equal (list w1 w2) (item-windows (tabbed-among bars))))))))

(test a-container-its-own-display-covers-is-drawn-as-before
  (with-framed-style
    (multiple-value-bind (wm near far w1 w2) (tabbed-pair-wm)
      (declare (ignore far))
      (add-floats (cell-of wm (pinned-context wm) "DP-1")
                  (append (floats-in-box w1) (floats-in-box w2)))
      (multiple-value-bind (entries bars) (drawn-there wm near)
        (is-true (tabbed-among entries))
        (is-true (tabbed-among bars))))))

(test a-container-its-own-display-covers-is-drawn-though-a-tier-below-holds-its-window
  (with-framed-style
    (multiple-value-bind (wm near far w1 w2) (tabbed-pair-wm)
      (add-floats (cell-of wm (pinned-context wm) "DP-1")
                  (append (floats-in-box w1) (floats-in-box w2)))
      (tile-last far w1)
      (multiple-value-bind (entries bars) (drawn-there wm near)
        (is-true (tabbed-among entries))
        (is-true (tabbed-among bars))))))

(test a-framed-embed-another-display-shows-is-not-drawn
  (with-framed-style
    (multiple-value-bind (wm host web) (two-cell-web-wm)
      (let ((a (first (adopted-windows :a))))
        (register-also wm a)
        (tile-last host a (embed-of wm web "DP-2"))
        (multiple-value-bind (entries bars) (drawn-there wm host)
          (is-true (find-if #'embedded-p entries) "DP-2 shows another context")
          (is-true (find-if #'embedded-p bars)))
        (hold wm web "DP-2")
        (use-other-display wm)
        (multiple-value-bind (entries bars) (drawn-there wm host)
          (is (null (find-if #'embedded-p entries)))
          (is (null (find-if #'embedded-p bars))))))))

(test move-window-from-a-context-the-window-is-not-seen-in-leaves-from-its-cell
  (multiple-value-bind (wm host web w1 w2) (two-cell-web-wm)
    (declare (ignore w1))
    (tile-last host w2)
    (let ((dest (add-context wm)))
      (with-manage-config
        (run-command wm #'move-window w2 dest web))
      (is (equal '("DP-2") (holds-on wm dest w2))))))

;;; A home whose monitor is away

(test an-embed-whose-home-is-away-shows-the-whole-cell-of-the-monitor-that-has-its-windows
  ;; (LABEL AWAY SHOWN): the displays that are away, each with its host, and the windows
  ;; the embed of DP-3's cell shows then, by name.
  (loop for (label away shown)
          in '(("hosted" (("DP-3" "DP-1")) (:w1 :w4))
               ("through two hosts" (("DP-3" "DP-2") ("DP-2" "DP-1")) (:w1 :w4))
               ("away with no host" (("DP-3" nil)) (:w3)))
        do (multiple-value-bind (wm host embeds) (three-display-embed-wm "DP-3")
             (let ((output (monitor-output (monitor-on wm "DP-3"))))
               (loop for (connector its-host) in away
                     do (leave-hosted wm connector its-host))
               (is (equal (list shown)
                          (mapcar (lambda (windows) (mapcar #'window-proxy windows))
                                  (embedded-windows wm host)))
                   "~A" label)
               (setf (monitor-output (monitor-on wm "DP-3")) output)
               (is (equal '((:w3))
                          (mapcar (lambda (windows) (mapcar #'window-proxy windows))
                                  (embedded-windows wm host)))
                   "~A: connected again" label)
               (is (equal embeds (tree-embeds (cell-tree host)))
                   "~A: the embed changed" label)))))

(test an-edit-through-an-embed-whose-home-is-away-changes-the-cell-on-view
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm "DP-3")
    (declare (ignore embeds))
    (destructuring-bind (w1 w2 w3 w4) windows
      (declare (ignore w2 w3))
      (leave-hosted wm "DP-3" "DP-1")
      (edit-holding-tree host w1 (lambda (tree) (tree-swap tree w1 :next)) wm)
      (is (equal (list w4 w1) (tree-windows (cell-tree (cell-of wm "web" "DP-1"))))))))

(test of-two-embeds-that-have-one-home-the-first-shows-it
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm "DP-3" "DP-1")
    (declare (ignore embeds))
    (destructuring-bind (w1 w2 w3 w4) windows
      (declare (ignore w2 w3))
      (leave-hosted wm "DP-3" "DP-1")
      (is (equal (list (list w1 w4) '()) (embedded-windows wm host))))))

(test an-embed-that-would-show-its-own-cell-shows-nothing
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm)
    (declare (ignore host embeds))
    (let ((own (cell-of wm "web" "DP-1")))
      (tile-last own (embed-of wm "web" "DP-3"))
      (leave-hosted wm "DP-3" "DP-1")
      (is (equal '(()) (embedded-windows wm own)))
      ;; the switcher offers what an embed shows, focused or not, and the cell's own windows
      ;; only once focused
      (hold wm "web" "DP-1")
      (focus-in-order (wm-seat wm) own (list (first windows)) wm)
      (is (equal (list (first windows))
                 (mapcar #'occurrence-window (switch-occurrences (wm-seat wm) wm)))))))

(test an-embed-of-a-monitor-the-wm-does-not-have-shows-nothing
  (multiple-value-bind (wm host) (three-display-embed-wm)
    (tile-last host (embed (context-id (find-context wm "web")) "gone"))
    (is (equal '(()) (embedded-windows wm host)))))

(test the-title-of-an-embed-whose-home-is-away-names-the-display-on-view
  (multiple-value-bind (wm host embeds) (three-display-embed-wm "DP-3")
    (leave-hosted wm "DP-3" "DP-2")
    (is (equal "web · DP-2"
               (orrery.wm::item-caption
                wm (cdr (assoc (first embeds) (cell-shown-embeds wm host))))))))
