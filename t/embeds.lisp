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
                           (lambda (id)
                             (let ((target (getf targets id)))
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
      (setf (seat-focus seat (presented-cell wm)) 'y)
      (switch-to-context wm other)
      (embed-context wm (find-context wm "home"))
      (setf (seat-focus seat (presented-cell wm)) 'x)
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
