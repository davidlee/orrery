;;;; The pure drop applier: puts, swaps and their fields (SL-040 PHASE-02).

(in-package #:orrery/tests)

(def-suite* drop :in :unit)

;;; Carrying: what a press takes

(test carried-item-carries-a-window-or-its-whole-float
  (let* ((box (apply #'rect *float-box*))
         (container (tree-of '(share-h () c d)))
         (floating (floating-entries
                    (list 'p nil box)
                    (list container '(:minimised :on) (rect 0 0 1 1)))))
    (multiple-value-bind (item floating-p) (carried-item floating 'a)
      (is (eq 'a item) "a tiled window carries itself")
      (is-false floating-p))
    (multiple-value-bind (item floating-p) (carried-item floating 'p)
      (is (eq 'p item) "a plain float carries itself")
      (is-true floating-p))
    (multiple-value-bind (item floating-p) (carried-item floating 'c)
      (is (eq container item) "a window of a floating container carries the container")
      (is-true floating-p))))

(test bar-carried-item-carries-the-subject-or-its-whole-float
  (let* ((box (apply #'rect *float-box*))
         (container (tree-of '(share-h () c d)))
         (tiled-container (tree-of '(share-v () e f)))
         (floating (floating-entries
                    (list 'p nil box)
                    (list container nil (rect 0 0 1 1)))))
    (flet ((check (subject item floating-p)
             (multiple-value-bind (got got-p) (bar-carried-item floating subject)
               (is (eq item got) "~S carried ~S" subject item)
               (is (eq floating-p got-p) "~S floating-p ~S" subject floating-p))))
      (check 'p 'p t)                         ; plain float title
      (check container container t)           ; folded strip of a floating container
      (check 'a 'a nil)                       ; tile title
      (check 'c 'c nil)                       ; title or tab inside a floating container
      (check tiled-container tiled-container nil)))) ; folded strip of a tiled container

;;; Putting: each row of the table

(test dropped-beside-puts-item-beside-target-with-marks-restored
  (let* ((tree (tree-set-marks (tree-of '(share-h () (a 3 1/4) (b 2) c))
                               'a (constantly '(:minimised :on))))
         (floating (floating-list-of '((p))))
         (proposal (proposal :beside :target 'b :where :left)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*) "the floats are unchanged")
      (is-tree '(share-h () (:minimised a) (b 2) c) tree*)
      (let ((child (tree-child tree* 'a)))
        (is (eql 1 (child-weight child)) "tree-insert gives weight 1")
        (is (null (child-width child)) "tree-insert gives no width")
        (is (null (child-box child)))))))

(test dropped-band-puts-item-beside-its-ancestor
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (floating (floating-list-of '((p))))
         (ancestor (tree-container-of tree 'b))
         (proposal (proposal :band :target ancestor :where :right)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () (share-v () b c) a) tree*))))

(test dropped-band-resolves-an-ancestor-that-held-item-again-after-the-take
  (let* ((tree (stamped '(share-h () l (share-v () a b c) r)))
         (floating (floating-list-of '((p))))
         (old-ancestor (tree-container-of tree 'a))
         (proposal (proposal :band :target old-ancestor :where :left)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is (not (eq old-ancestor (tree-container-of tree* 'b)))
          "fixture: the take rebuilt the ancestor")
      (is (equal (container-id old-ancestor)
                 (container-id (tree-container-of tree* 'b))))
      (is-tree '(share-h () l a (share-v () b c) r) tree*)
      (is (equal '(share-h () l (share-v () b c) r a)
                 (tree-form (tree-insert (taken-out tree floating 'a)
                                         'a (list :beside old-ancestor :left))))
          "fixture: an unresolvable old ancestor would fall back to :last"))))

(test dropped-join-on-a-title-groups-target-and-item-at-its-slot
  (let* ((tree (tree-set-marks (tree-of '(share-h () a b c))
                               'a (constantly '(:minimised :on))))
         (floating (floating-list-of '((p))))
         (proposal (proposal :join :target 'b)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () (tabbed () b (:minimised a)) c) tree*))))

(test dropped-join-on-a-title-keeps-the-slot-s-weight-and-width
  (let* ((tree (tree-of '(share-h () (a 2 1/5) (b 3 1/3))))
         (floating (floating-list-of '((p))))
         (proposal (proposal :join :target 'b)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () ((tabbed () (b 1 1/3) a) 3 1/3)) tree*)
      (let ((slot (first (container-children tree*)))
            (joined (tree-child tree* 'a)))
        (is (eql 3 (child-weight slot)) "the group takes the slot's weight")
        (is (eql 1/3 (child-width slot)) "the group takes the slot's width")
        (is (eql 1 (child-weight joined)) "the item enters at weight 1")
        (is (null (child-width joined)) "the item enters with no width")))))

(test an-edge-or-band-drop-in-a-strip-follows-the-column-rule
  (let ((*column-rule* 'share-v))
    (let* ((tree (tree-of '(run-h (:column-rule tabbed) a (share-v () b c) w)))
           (column (tree-container-of tree 'b))
           (floating (floating-list-of '((p)))))
      (multiple-value-bind (tree* floating* applied-p)
          (dropped tree floating 'w
                   (proposal :beside :target 'a :where :top :window 'w))
        (is-true applied-p)
        (is (eq floating floating*) "the floats are unchanged")
        (is-tree '(run-h (:column-rule tabbed) (tabbed () w a) (share-v () b c))
                 tree*))
      (multiple-value-bind (tree* floating* applied-p)
          (dropped tree floating 'w
                   (proposal :band :target column :where :top :window 'w))
        (is-true applied-p)
        (is (eq floating floating*) "the floats are unchanged")
        (is-tree '(run-h (:column-rule tabbed) a (tabbed () w (share-v () b c)))
                 tree*)))
    (let* ((tree (tree-of '(run-h (:column-rule accordion) a b)))
           (floating (floating-list-of '((p)))))
      (multiple-value-bind (tree* floating* applied-p)
          (dropped tree floating 'a
                   (proposal :join :target 'b :window 'a))
        (is-true applied-p)
        (is (eq floating floating*) "the floats are unchanged")
        (is-tree '(run-h (:column-rule accordion) (tabbed () b a)) tree*)))))

(test dropped-join-on-a-tab-inserts-item-before-or-after-the-tab
  (flet ((drop-at (where expected)
           (let* ((tree (stamped '(share-h () a (tabbed () b c d))))
                  (floating (floating-list-of '((p))))
                  (group (tree-container-of tree 'b))
                  (proposal (proposal :join :target group :where where)))
             (multiple-value-bind (tree* floating* applied-p)
                 (dropped tree floating 'a proposal)
               (is-true applied-p)
               (is (eq floating floating*))
               (is-tree expected tree*)))))
    (drop-at '(:before c) '(share-h () (tabbed () b a c d)))
    (drop-at '(:after c) '(share-h () (tabbed () b c a d)))))

(test dropped-float-appends-an-item-to-the-floating-list
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (tree (tree-set-marks (tree-of '(share-h () a b))
                               'a (constantly '(:maximized :on))))
         (floating (floating-entries (list 'p nil other)))
         (proposal (proposal :float :box box)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is-tree '(share-h () b) tree*)
      (is (equal '((p) (a :maximized :on)) (floating-list-form floating*)))
      (let ((entry (second floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry))))
      (is (equalp other (child-box (first floating*)))))))

;;; A plain float target is lifted before the put

(test dropped-lifts-a-plain-float-for-beside-to-share-h-or-share-v
  (let ((box (apply #'rect *float-box*)))
    (flet ((drop-beside (side expected)
             (let* ((tree (tree-of '(share-h () a b)))
                    (floating (floating-entries
                               (list 'p '(:maximized :on) box)))
                    (proposal (proposal :beside :target 'p :where side)))
               (multiple-value-bind (tree* floating* applied-p)
                   (dropped tree floating 'a proposal)
                 (is-true applied-p "~S" side)
                 (is-tree '(share-h () b) tree*)
                 (is (equal (list expected) (floating-list-form floating*))
                     "~S: ~S" side (floating-list-form floating*))
                 (let ((entry (first floating*)))
                   (is (equalp box (child-box entry)))
                   (is (eql 1 (child-weight entry)))
                   (is (null (child-width entry)))
                   (is (null (child-marks entry)))
                   (is (equal '(:maximized :on)
                              (child-marks (tree-child (child-item entry) 'p)))))))))
      (drop-beside :left '((share-h () a p)))
      (drop-beside :right '((share-h () p a)))
      (drop-beside :top '((share-v () a p)))
      (drop-beside :bottom '((share-v () p a))))))

(test dropped-lifts-a-plain-float-for-join-on-its-title-to-tabbed
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a b)))
         (floating (floating-entries (list 'p '(:maximized :on) box)))
         (proposal (proposal :join :target 'p)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is-tree '(share-h () b) tree*)
      (is (equal '(((tabbed () p a))) (floating-list-form floating*)))
      (let ((entry (first floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))
        (is (null (child-marks entry)))
        (is (equal '(:maximized :on)
                   (child-marks (tree-child (child-item entry) 'p))))))))

;;; The design's worked example

(test dropped-does-the-design-example-beside-in-a-tabbed-float
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-set-marks (tree-of '(share-h () w1 (w2 2 1/5) w3))
                               'w2 (constantly '(:minimised :off))))
         (floating (floating-entries (list '(tabbed () w5 w6) nil box)))
         (proposal (proposal :beside :target 'w5 :where :left)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'w2 proposal)
      (is-true applied-p)
      (is-tree '(share-h () w1 w3) tree*)
      (is (equal '(((tabbed () (share-h () w2 w5) w6)))
                 (floating-list-form floating*)))
      (let ((entry (first floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))
        (is (null (child-marks entry)))
        (is (equal '(:minimised :off)
                   (child-marks (tree-child (child-item entry) 'w2))))))))

;;; Settling

(test dropped-settles-its-result-so-settling-again-changes-nothing
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a (b 2 1/5) c)))
         (floating (floating-entries (list '(tabbed () d e) nil box)))
         (proposal (proposal :join :target 'b)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (let ((settled-tree (normalise tree*))
            (settled-floating (remove nil (mapcar #'settled-entry floating*))))
        (is (equal (tree-form tree*) (tree-form settled-tree)))
        (is (equal (floating-list-form floating*)
                   (floating-list-form settled-floating)))
        (is (equalp (mapcar #'child-box floating*)
                    (mapcar #'child-box settled-floating)))))))

(test dropped-r7-leaves-a-plain-float-when-a-two-window-float-loses-one
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a b)))
         (floating (floating-entries (list '(tabbed () c d) nil box)))
         (proposal (proposal :beside :target 'a :where :left)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'c proposal)
      (is-true applied-p)
      (is-tree '(share-h () c a b) tree*)
      (is (equal '((d)) (floating-list-form floating*)))
      (let ((entry (first floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))))))

;;; An item rebuilt under the same id since the grab

(test dropped-carries-a-rebuilt-container-by-id-for-take-and-put
  (let* ((mint (counting-minter))
         (box (apply #'rect *float-box*))
         (container (stamped '(share-h () c d) mint))
         (old container)
         (edited (tree-set-marks container 'c (constantly '(:maximized :on))))
         (tree (stamped '(share-h () a b) mint))
         (floating (list (child edited 1 nil nil box)))
         (proposal (proposal :beside :target 'a :where :right)))
    (is (not (eq old edited)) "fixture: the marks edit rebuilt the container")
    (is (equal (container-id old) (container-id edited)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating old proposal)
      (is-true applied-p)
      (is (same-set-p '(a b c d)
                      (append (tree-windows tree*) (floating-windows floating*)))
          "every window appears once")
      (is (null (floating-windows floating*)))
      (is-tree '(share-h () a (share-h () c d) b) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'c))))
      (let ((child (tree-child tree* (tree-container-of tree* 'c))))
        (is (eql 1 (child-weight child)))
        (is (null (child-width child)))
        (is (null (child-box child)))))))

(test dropped-swaps-a-rebuilt-container-by-id-without-duplicating-windows
  (let* ((mint (counting-minter))
         (box (apply #'rect *float-box*))
         (container (stamped '(share-h () c d) mint))
         (old container)
         (edited (tree-set-marks container 'c (constantly '(:maximized :on))))
         (tree (tree-set-marks
                (stamped '(share-h () (a 2 1/5) (b 3 1/3)) mint)
                'a (constantly '(:fullscreen :on))))
         (floating (list (child edited 1 nil nil box)))
         (proposal (proposal :swap :target 'a)))
    (is (not (eq old edited)) "fixture: the marks edit rebuilt the container")
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating old proposal)
      (is-true applied-p)
      (is (same-set-p '(a b c d)
                      (append (tree-windows tree*) (floating-windows floating*)))
          "every window appears once")
      (is-tree '(share-h () ((share-h () c d) 2 1/5) (b 3 1/3)) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'c))))
      (is (equal '((a :fullscreen :on)) (floating-list-form floating*)))
      (let ((entry (first floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))))))

(test dropped-swaps-a-target-container-rebuilt-under-its-id
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () (a 2 1/5) (b 3 1/3) (share-v () c d)) mint))
         (old-target (tree-container-of tree 'c))
         (edited (tree-set-marks tree 'd (constantly '(:maximized :on))))
         (floating (floating-list-of '((p))))
         (proposal (proposal :swap :target old-target)))
    (is (not (eq old-target (tree-container-of edited 'c)))
        "fixture: the marks edit rebuilt the target container")
    (multiple-value-bind (tree* floating* applied-p)
        (dropped edited floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () ((share-v () c d) 2 1/5) (b 3 1/3) a) tree*)
      (is (same-set-p '(a b c d) (tree-windows tree*)))
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'd))))
      (let ((child (tree-child tree* 'a)))
        (is (eql 1 (child-weight child)))
        (is (null (child-width child)))
        (is (null (child-box child)))))))

;;; Every swap row, fields included

(test dropped-swaps-two-tiles-slots-keeping-marks-and-fields
  (let* ((tree (tree-set-marks
                (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3 1/3)))
                                'a (constantly '(:maximized :on)))
                'b (constantly '(:minimised :on))))
         (floating (floating-list-of '((p))))
         (proposal (proposal :swap :target 'b)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () ((:minimised b) 2 1/5) (a 3 1/3)) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'a))))
      (is (equal '(:minimised :on) (child-marks (tree-child tree* 'b))))
      (is (null (child-box (tree-child tree* 'a))))
      (is (null (child-box (tree-child tree* 'b)))))))

(test dropped-swaps-a-window-of-a-floating-container-with-a-tile
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-set-marks
                (tree-of '(share-h () (a 2 1/5) (b 3 1/3)))
                'a (constantly '(:fullscreen :on))))
         (inner (tree-set-marks (tree-of '(share-h () (c 3 1/3) d))
                                'c (constantly '(:maximized :on))))
         (floating (list (child inner 1 nil nil box)))
         (proposal (proposal :swap :target 'a)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'c proposal)
      (is-true applied-p)
      (is-tree '(share-h () (c 2 1/5) (b 3 1/3)) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'c))))
      (is (null (child-box (tree-child tree* 'c))))
      (is (equal '(((share-h () (a 3 1/3) d))) (floating-list-form floating*)))
      (let ((entry (first floating*)))
        (is (equalp box (child-box entry)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))
        (is (equal '(:fullscreen :on)
                   (child-marks (tree-child (child-item entry) 'a))))
        (is (null (child-box (tree-child (child-item entry) 'a))))))))

(test dropped-swaps-a-carried-tile-with-a-window-of-a-floating-container
  (multiple-value-bind (tree floating applied-p)
      (dropped (tree-of '(share-h () (a 2 1/5) b))
               (boxed-floating-list `(((share-h () (c 3 1/3) d) ,*float-box*)))
               'a (proposal :swap :target 'c))
    (is-true applied-p)
    (is-tree '(share-h () (c 2 1/5) b) tree)
    (is (equal '(((share-h () (a 3 1/3) d))) (floating-list-form floating)))
    (is (equalp (apply #'rect *float-box*) (child-box (first floating))))))

(test dropped-swaps-windows-of-two-floating-containers
  (let ((tree (tree-of '(share-h () x)))
        (boxes '((1/4 1/4 1/2 1/2) (3/4 3/4 1/5 1/5))))
    (multiple-value-bind (tree* floating applied-p)
        (dropped tree
                 (boxed-floating-list (mapcar #'list '((share-h () (a 2 1/5) b)
                                                       (share-v () (c 3 1/3) d))
                                              boxes))
                 'a (proposal :swap :target 'c))
      (is-true applied-p)
      (is (eq tree tree*) "the tree is unchanged")
      (is (equal '(((share-h () (c 2 1/5) b)) ((share-v () (a 3 1/3) d)))
                 (floating-list-form floating)))
      (is (equalp (loop for box in boxes collect (apply #'rect box))
                  (mapcar #'child-box floating))))))

(test dropped-swaps-a-tile-with-a-plain-float-keeping-fields
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (tree (tree-set-marks
                (tree-of '(share-h () (a 2 1/5) (b 3)))
                'a (constantly '(:maximized :on))))
         (floating (floating-entries
                    (list 'q nil other)
                    (list 'p '(:minimised :on) box)))
         (proposal (proposal :swap :target 'p)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is-tree '(share-h () ((:minimised p) 2 1/5) (b 3)) tree*)
      (is (null (child-box (tree-child tree* 'p))))
      (is (equal '(:minimised :on) (child-marks (tree-child tree* 'p))))
      (is (equal '((q) (a :maximized :on)) (floating-list-form floating*)))
      (is (equalp other (child-box (first floating*))))
      (is (equalp box (child-box (second floating*))))
      (is (eql 1 (child-weight (second floating*))))
      (is (null (child-width (second floating*))))
      (is (same-set-p '(a b p q)
                      (append (tree-windows tree*) (floating-windows floating*)))))))

(test dropped-swaps-a-whole-float-with-a-tile-keeping-fields
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (tree (tree-set-marks
                (tree-of '(share-h () (a 2 1/5) (b 3)))
                'a (constantly '(:minimised :on))))
         (floating (floating-entries
                    (list 'q nil other)
                    (list 'p '(:maximized :on) box)))
         (proposal (proposal :swap :target 'a)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'p proposal)
      (is-true applied-p)
      (is-tree '(share-h () (p 2 1/5) (b 3)) tree*)
      (is (null (child-box (tree-child tree* 'p))))
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'p))))
      (is (equal '((q) (a :minimised :on)) (floating-list-form floating*)))
      (is (equalp other (child-box (first floating*))))
      (is (equalp box (child-box (second floating*))))
      (is (eql 1 (child-weight (second floating*))))
      (is (null (child-width (second floating*))))
      (is (same-set-p '(a b p q)
                      (append (tree-windows tree*) (floating-windows floating*)))))))

(test dropped-swaps-two-plain-floats-boxes-and-positions
  (let* ((box1 (apply #'rect *float-box*))
         (box2 (rect 3/4 3/4 1/5 1/5))
         (tree (tree-of '(share-h () a)))
         (floating (floating-entries
                    (list 'p '(:maximized :on) box1)
                    (list 'q '(:minimised :on) box2)))
         (proposal (proposal :swap :target 'q)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'p proposal)
      (is-true applied-p)
      (is (eq tree tree*) "the tree is unchanged")
      (is (equal '((q :minimised :on) (p :maximized :on))
                 (floating-list-form floating*)))
      (is (equalp box1 (child-box (first floating*))))
      (is (equalp box2 (child-box (second floating*))))
      (dolist (entry (list (first floating*) (second floating*)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))))))

(test dropped-swaps-a-whole-float-with-an-item-in-another-floating-container
  (let* ((box1 (apply #'rect *float-box*))
         (box2 (rect 3/4 3/4 1/5 1/5))
         (tree (tree-of '(share-h () a)))
         (inner (tree-set-marks (tree-of '(share-h () (c 2 1/5) d))
                                'c (constantly '(:minimised :on))))
         (floating (floating-entries
                    (list 'p '(:maximized :on) box1)
                    (list inner nil box2)))
         (proposal (proposal :swap :target 'c)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'p proposal)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '((c :minimised :on) ((share-h () (p 2 1/5) d)))
                 (floating-list-form floating*)))
      (is (equalp box1 (child-box (first floating*))))
      (is (equalp box2 (child-box (second floating*))))
      (is (eql 1 (child-weight (first floating*))))
      (is (null (child-width (first floating*))))
      (let ((p-child (tree-child (child-item (second floating*)) 'p)))
        (is (eql 2 (child-weight p-child)))
        (is (eql 1/5 (child-width p-child)))
        (is (null (child-box p-child)))
        (is (equal '(:maximized :on) (child-marks p-child)))))))

(test dropped-swap-refuses-self-and-an-item-inside-the-carried-float
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a b)))
         (container (tree-of '(share-h () c d)))
         (floating (floating-entries (list container nil box))))
    (flet ((refused (item target)
             (multiple-value-bind (tree* floating* applied-p)
                 (dropped tree floating item
                          (proposal :swap :target target))
               (is-false applied-p "~S ~S should refuse" item target)
               (is (eq tree tree*) "~S ~S rebuilt the tree" item target)
               (is (eq floating floating*) "~S ~S rebuilt the floats" item target))))
      (refused 'a 'a)
      (refused container 'c))))

;;; Refusals and :box

(test dropped-box-changes-nothing-and-answers-applied
  (let* ((tree (stamped '(share-h () a b)))
         (floating (floating-entries
                    (list 'p nil (apply #'rect *float-box*))))
         (proposal (proposal :box)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'missing proposal)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (eq floating floating*)))))

(test dropped-refuses-a-missing-item-or-target-keeping-both-collections-eq
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-entries
                    (list 'p nil (apply #'rect *float-box*)))))
    (flet ((refused (item operation target)
             (multiple-value-bind (tree* floating* applied-p)
                 (dropped tree floating item
                          (proposal operation :target target :where :left))
               (is-false applied-p "~S ~S ~S should fail" item operation target)
               (is (eq tree tree*) "~S ~S ~S rebuilt the tree" item operation target)
               (is (eq floating floating*)
                   "~S ~S ~S rebuilt the floats" item operation target))))
      (refused 'missing :beside 'a)
      (refused 'a :beside 'missing)
      (refused 'missing :swap 'a)
      (refused 'a :swap 'missing))))

(test dropped-refuses-a-missing-join-anchor-keeping-both-collections-eq
  (let* ((tree (tree-of '(share-h () a (tabbed () b c))))
         (floating (floating-list-of '((p))))
         (group (tree-container-of tree 'b)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a
                 (proposal :join :target group :where '(:before missing)))
      (is-false applied-p)
      (is (eq tree tree*))
      (is (eq floating floating*)))))

(test dropped-refuses-a-slotless-root-target-keeping-both-collections-eq
  (let* ((tree (stamped '(share-h () a b)))
         (floating (floating-list-of '((p))))
         (proposal (proposal :beside :target tree :where :left)))
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-false applied-p)
      (is (eq tree tree*))
      (is (eq floating floating*)))))

;;; SL-040 PHASE-03: the drop proposal and band geometry (VT-1, VT-2)

(test layer-shows-p-is-true-in-a-hit-rect-and-false-outside
  ;; (share-h a b): A's hit rect is (5 5 490 590), its body starts at (8 8), and the gap is x 495..505.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (is-true (layer-shows-p plan '(5 . 300)) "ring band of A is in A's hit rect")
    (is-false (layer-shows-p plan '(500 . 300)) "the gap between A and B")
    (is-false (layer-shows-p plan '(-5 . 300)) "outside the plan")))

(test layer-shows-p-reads-a-folded-strips-bar-box
  ;; (accordion a b): A's hit rect (5 5 990 570) ends above B's strip box (8 572 984 20).
  (let* ((plan (barred-plan '(accordion () a b) :history '(a) :style (barred-style)))
         (point (bar-press-point plan 'b)))
    (is (null (hit-tile plan point)) "fixture: the strip lies outside every hit rect")
    (is-true (layer-shows-p plan point) "the folded strip's bar box")
    (is-false (layer-shows-p plan (cons (car point) 600)) "below the strip")))

(test drop-site-names-an-inactive-tab-by-its-span
  ;; (tabbed a b) with history (a): A's tab is x 8..500, B's inactive tab x 500..992.
  (let* ((plan (barred-plan '(tabbed () a b) :history '(a) :style (barred-style)))
         (point (bar-press-point plan 'b)))
    (is (eq 'a (hit-tile plan point)) "fixture: the body hit is the active tab")
    (multiple-value-bind (window bar item) (drop-site plan point)
      (is (eq 'b window) "window")
      (is (eq 'b item) "item under the pointer")
      (is-true bar "a placed bar")
      (is (eq :tab (bar-kind (orrery.model::placed-bar-bar bar)))))))

(test drop-site-reads-a-bar-before-its-body
  ;; (share-h a b) with title bars: B's title box is (508 8 484 20); its body is y 28..592.
  (let* ((plan (barred-plan '(share-h () a b) :history '(a)
                            :style (barred-style :title-bars t)))
         (title (bar-press-point plan 'b)))
    (multiple-value-bind (window bar item) (drop-site plan title)
      (is (eq 'b window))
      (is (eq 'b item))
      (is-true bar)
      (is (eq :title (bar-kind (orrery.model::placed-bar-bar bar)))))
    (multiple-value-bind (window bar item) (drop-site plan '(750 . 300))
      (is (eq 'b window))
      (is (eq 'b item))
      (is-false bar))
    (multiple-value-bind (window bar item) (drop-site plan '(500 . 300))
      (is-false window)
      (is-false bar)
      (is-false item))))

(test drop-proposal-beside-picks-the-nearest-edge
  ;; (share-h a b): B's tile is (500 0 500 600); each point is 20px inside one edge.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (loop for (point side) in '(((520 . 300) :left)
                                ((975 . 300) :right)
                                ((750 . 20) :top)
                                ((750 . 580) :bottom))
          do (is-proposal
              (drop-proposal (drop-drag 'a point plan) plan nil nil
                             :band-width 24 :floating-drawn-p t)
              :beside 'b side 'b))))

(test drop-proposal-root-edge-falls-back-to-beside
  ;; (share-h a b): B's tile right edge x=1000 is the root content edge; (990 . 300) is 10px inside it.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (is-proposal (drop-proposal (drop-drag 'a '(990 . 300) plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :beside 'b :right 'b)))

(test drop-proposal-band-targets-the-parent-across-the-shared-edge
  ;; (share-h a (share-v b c)): B's tile is (500 0 500 300), its parent column content (500 0 500 600).
  (let* ((plan (barred-plan '(share-h () a (share-v () b c)) :history '(b)
                            :style (barred-style)))
         (parent (tree-container-of (plan-tree plan) 'b)))
    (is-proposal (drop-proposal (drop-drag 'a '(990 . 150) plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :band parent :right 'b)))

(test drop-proposal-joins-a-title
  ;; (share-h a b) titled: B's title bar is (508 8 484 20), its span the whole width.
  (let* ((plan (barred-plan '(share-h () a b) :history '(a)
                            :style (barred-style :title-bars t)))
         (point (bar-press-point plan 'b)))
    (is-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :join 'b nil 'b)))

(test drop-proposal-joins-each-half-of-a-tab
  ;; (share-h a (tabbed b c)): tab bar box (508 8 484 20); B's tab x 508..750 splits at 629.
  (let* ((plan (barred-plan '(share-h () a (tabbed () b c)) :history '(a b)
                            :style (barred-style)))
         (group (tree-container-of (plan-tree plan) 'b)))
    (flet ((propose (fraction)
             (drop-proposal (drop-drag 'a (bar-press-point plan 'b :fraction fraction) plan)
                            plan nil nil :band-width 24 :floating-drawn-p t)))
      (is-proposal (propose 1/4) :join group '(:before b) 'b)
      (is-proposal (propose 3/4) :join group '(:after b) 'b))))

(test drop-proposal-alt-swaps-the-item-under-the-pointer
  ;; (share-h a b): point (750 . 300) is in B's body.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (is-proposal (drop-proposal (drop-drag 'a '(750 . 300) plan) plan nil t
                                :band-width 24 :floating-drawn-p t)
                 :swap 'b nil 'b)))

(test drop-proposal-alt-over-a-containers-tab-swaps-the-container
  ;; (share-h (share-v a b) (tabbed (share-v c d) e)): the tabbed tab for the share-v is x 508..750.
  (let* ((plan (barred-plan '(share-h () (share-v () a b)
                                       (tabbed () (share-v () c d) e))
                            :history '(a c) :style (barred-style)))
         (target (tree-container-of (plan-tree plan) 'c))
         (point (bar-press-point plan target)))
    (is-proposal (drop-proposal (drop-drag 'a point plan) plan nil t
                                :band-width 24 :floating-drawn-p t)
                 :swap target nil 'c)))

(test drop-proposal-alt-over-a-disjoint-containers-tab-swaps-it
  ;; Same plan: left share-v (a b) and right share-v (c d) are disjoint; the point is on the right one's tab.
  (let* ((plan (barred-plan '(share-h () (share-v () a b)
                                       (tabbed () (share-v () c d) e))
                            :history '(a c) :style (barred-style)))
         (item (tree-container-of (plan-tree plan) 'a))
         (target (tree-container-of (plan-tree plan) 'c))
         (point (bar-press-point plan target)))
    (is-proposal (drop-proposal (drop-drag item point plan) plan nil t
                                :band-width 24 :floating-drawn-p t)
                 :swap target nil 'c)))

(test drop-proposal-alt-over-a-tab-of-a-container-holding-item-refuses
  ;; (share-h a (tabbed (share-v b c) d)): the share-v holding b is the first tab x 508..750.
  (let* ((plan (barred-plan '(share-h () a (tabbed () (share-v () b c) d))
                            :history '(a b) :style (barred-style)))
         (container (tree-container-of (plan-tree plan) 'b))
         (point (bar-press-point plan container)))
    (is-no-proposal
     (drop-proposal (drop-drag 'b point plan) plan nil t
                    :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-a-tier-above-its-shows-point
  ;; (share-h a b) base; the tier above draws p at (600 200 200 200), covering (700 . 300) but not (900 . 300).
  (let* ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style)))
         (above (list (a-tier (tiled-plan '((p 600 200 200 200)))
                              :cell :pin :layer :floating))))
    (is-no-proposal
     (drop-proposal (drop-drag 'a '(700 . 300) plan) plan above nil
                    :band-width 24 :floating-drawn-p t))
    (is-proposal
     (drop-proposal (drop-drag 'a '(900 . 300) plan) plan above nil
                    :band-width 24 :floating-drawn-p t)
     :beside 'b :right 'b)))

(test drop-proposal-a-tier-above-refuses-a-tile-and-a-float-with-floats-hidden
  ;; A tiled cell of (share-h a b) with its float layer hidden; tier above p covers (700 . 300) over B.
  (let* ((full (evaluated-plan '(share-h () a b) :area *wide-area* :history '(a)
                               :style (barred-style)
                               :floating '((f (1/4 1/4 1/2 1/2)))))
         (plan (layer-plan full :tiled))
         (above (list (a-tier (tiled-plan '((p 600 200 200 200)))
                              :cell :pin :layer :floating)))
         (point '(700 . 300)))
    (is-true (drop-proposal (drop-drag 'a point plan) plan nil nil
                            :band-width 24 :floating-drawn-p nil)
             "fixture: without the tier above the tile is a target")
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan above nil
                                   :band-width 24 :floating-drawn-p nil))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan :floating-p t) plan above nil
                                   :band-width 24 :floating-drawn-p t))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan :floating-p t) plan above nil
                                   :band-width 24 :floating-drawn-p nil))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan :floating-p t) plan nil nil
                                   :band-width 24 :floating-drawn-p nil))))

(test drop-proposal-refuses-a-folded-pad-containers-strip-over-a-tile
  ;; Base (share-h a b): B's hit rect (505 5 490 590); a pad's folded container strip box is (253 153 494 20), covering (600 . 163).
  (let* ((base (barred-plan '(share-h () a b) :history '(a) :style (barred-style)))
         (pad (evaluated-plan '(share-h () a) :area *wide-area* :history '(a)
                              :style (barred-style)
                              :floating (list (list '(share-v () c d)
                                                    '(1/4 1/4 1/2 1/2)
                                                    '(:minimised :on)))))
         (pad-float (layer-plan pad :floating))
         (above (list (a-tier pad-float :cell :pad :layer :floating)))
         (point '(600 . 163)))
    (is (eq 'b (hit-tile base point)) "fixture: the point is over B's tile")
    (is (null (hit-tile pad-float point)) "fixture: no pad hit rect covers it")
    (is-true (layer-shows-p pad-float point) "fixture: the pad strip shows the point")
    (is-no-proposal (drop-proposal (drop-drag 'a point base) base above nil
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-a-folded-floating-containers-strip-over-a-tile
  ;; Cell (share-h a b) with folded floating share-v (c d) at box (1/4 1/4 1/2 1/2): strip box (253 153 494 20) over B at (600 . 163).
  (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area* :history '(a)
                               :style (barred-style)
                               :floating (list (list '(share-v () c d)
                                                     '(1/4 1/4 1/2 1/2)
                                                     '(:minimised :on)))))
         (float-layer (layer-plan plan :floating))
         (point '(600 . 163)))
    (is (eq 'b (hit-tile (layer-plan plan :tiled) point)) "fixture: over B's tile")
    (is (null (hit-tile float-layer point)) "fixture: no float hit rect covers it")
    (is-true (layer-shows-p float-layer point) "fixture: the float strip shows the point")
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-alt-refuses-a-minimised-plain-floats-bar
  ;; Open tiles (share-h a b) with f minimised at box (1/2 1/2 1/4 1/4): its strip box is (503 303 244 20).
  (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area* :history '(a)
                               :style (barred-style)
                               :floating '((f (1/2 1/2 1/4 1/4) (:minimised :on)))))
         (point (bar-press-point plan 'f)))
    (multiple-value-bind (window bar item) (drop-site plan point)
      (is (eq 'f window))
      (is (eq 'f item))
      (is-true bar))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil t
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-alt-refuses-a-folded-strip
  ;; (accordion a b): B's folded strip box is (8 572 984 20).
  (let* ((plan (barred-plan '(accordion () a b) :history '(a) :style (barred-style)))
         (point (bar-press-point plan 'b)))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil t
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-floating-p-over-a-folded-strip-floats-while-alt-refuses
  ;; (accordion a b): B's folded strip box is (8 572 984 20); dragging a with FLOATING-P.
  (let* ((plan (barred-plan '(accordion () a b) :history '(a) :style (barred-style)))
         (point (bar-press-point plan 'b))
         (float-drag (drop-drag 'a point plan :floating-p t)))
    (let ((proposal (drop-proposal float-drag plan nil nil
                                   :band-width 24 :floating-drawn-p t)))
      (is-proposal proposal :float nil nil nil)
      (is-true (proposal-box proposal) "a :float carries a box"))
    (is-no-proposal (drop-proposal float-drag plan nil t
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-a-folded-strip-for-a-tile
  ;; (accordion a b): B's folded strip box is (8 572 984 20), drag a as a tile.
  (let* ((plan (barred-plan '(accordion () a b) :history '(a) :style (barred-style)))
         (point (bar-press-point plan 'b)))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-a-minimised-bar
  ;; (tabbed a (:minimised b)): B's tab is x 500..992 and its child is minimised.
  (let* ((plan (barred-plan '(tabbed () a (:minimised b)) :history '(a)
                            :style (barred-style)))
         (point (bar-press-point plan 'b)))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))
    (is-no-proposal (drop-proposal (drop-drag 'a point plan) plan nil t
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-a-gap
  ;; (share-h a b): A's hit rect ends x=495 and B's starts x=505, so (500 . 300) is in the gap.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (is (null (drop-site plan '(500 . 300))) "fixture: no item in the gap")
    (is-no-proposal (drop-proposal (drop-drag 'a '(500 . 300) plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-outside-the-area
  ;; (share-h a b) in (0 0 1000 600): (-5 . 300) is left of the plan area.
  (let ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style))))
    (is-no-proposal (drop-proposal (drop-drag 'a '(-5 . 300) plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))))

(test drop-proposal-refuses-the-item-itself
  ;; (share-h a b) titled: (250 . 300) is in A's body, its title bar at (8 8 484 20).
  (let ((plan (barred-plan '(share-h () a b) :history '(a)
                           :style (barred-style :title-bars t))))
    (is-no-proposal (drop-proposal (drop-drag 'a '(250 . 300) plan) plan nil nil
                                   :band-width 24 :floating-drawn-p t))
    (is-no-proposal (drop-proposal (drop-drag 'a (bar-press-point plan 'a) plan)
                                   plan nil nil :band-width 24 :floating-drawn-p t))))

(test drop-proposal-floats-only-when-floating-drawn-p
  ;; (share-h a b) has no float entries; (750 . 300) is in B's body.
  (let* ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style)))
         (drag (drop-drag 'a '(750 . 300) plan :floating-p t)))
    (let ((proposal (drop-proposal drag plan nil nil
                                   :band-width 24 :floating-drawn-p t)))
      (is-proposal proposal :float nil nil nil)
      (is-true (proposal-box proposal) "a :float carries a box"))
    (is-no-proposal (drop-proposal drag plan nil nil
                                   :band-width 24 :floating-drawn-p nil))))

(test drop-proposal-plain-float-wins-over-the-tile-beneath
  ;; Tiles a b with open float f at box (1/4 1/4 1/2 1/2): F's tile (250 150 500 300) covers B at (600 . 300).
  (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area* :history '(a)
                               :style (barred-style)
                               :floating '((f (1/4 1/4 1/2 1/2)))))
         (point '(600 . 300)))
    (is (eq 'f (hit-tile plan point)) "fixture: float wins hit-tile")
    (is (eq 'b (hit-tile (layer-plan plan :tiled) point)) "fixture: B is beneath")
    (is-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :beside 'f :right 'f)))

(test dropped-joins-a-tab-of-a-tabbed-root-and-of-a-tabbed-float
  ;; The tabbed group is the root of its holding tree: the tiles' own root, or a
  ;; float's item.
  (let* ((mint (counting-minter))
         (tree (stamped '(tabbed () a b) mint))
         (group (stamped '(tabbed () c d) mint))
         (floating (floating-entries (list group nil (rect 1/4 1/4 1/2 1/2)))))
    (flet ((windows-after (item target anchor in)
             (multiple-value-bind (tree* floating* applied-p)
                 (dropped tree floating item
                          (proposal :join :target target :where (list :after anchor)))
               (is-true applied-p "~A after ~A was refused" item anchor)
               (tree-windows (if (eq in :tiled) tree* (child-item (first floating*)))))))
      (is (equal '(c a d) (windows-after 'a group 'c :floating)))
      (is (equal '(a c b) (windows-after 'c tree 'a :tiled)))
      (is (equal '(b a) (windows-after 'a tree 'b :tiled)) "a tab reordered"))))

;; Floats f (250 150 500 300) and g (100 60 500 300), g focused and so on top: F's
;; title, 20 high above its tile, lies partly under G's body.
(defun overlapping-floats-plan (history)
  "Tiles a b under the overlapping titled floats f and g, the first of HISTORY on top."
  (evaluated-plan '(share-h () a b) :area *wide-area* :history history
                  :style (barred-style :title-bars t)
                  :floating '((f (1/4 1/4 1/2 1/2)) (g (1/10 1/10 1/2 1/2)))))

(test drop-proposal-a-float-covers-the-title-of-the-float-beneath
  (let* ((plan (overlapping-floats-plan '(g f a)))
         (point (bar-press-point plan 'f :fraction 1/4))
         (proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                  :band-width 24 :floating-drawn-p t)))
    (is (eq 'g (hit-tile plan point)) "fixture: G is on top")
    (is-true proposal)
    (when proposal
      (is (eq :beside (proposal-operation proposal)))
      (is (eq 'g (proposal-target proposal)) "the drop went to the covered float")))
  ;; F on top: the same point is F's title.
  (let* ((plan (overlapping-floats-plan '(f g a)))
         (point (bar-press-point plan 'f :fraction 1/4)))
    (is-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :join 'f nil 'f)))

(test drop-proposal-floats-a-window-out-of-a-floating-container-at-its-size
  ;; (share-h c d) floats at (250 150 500 300): c and d are 250 by 300 each, and so
  ;; is the float either becomes, with no box remembered.
  (let ((plan (evaluated-plan '(share-h () a b) :area *wide-area* :history '(c a)
                              :style (barred-style)
                              :floating '(((share-h () c d) (1/4 1/4 1/2 1/2))))))
    (dolist (item '(c d))
      (let* ((proposal (drop-proposal (drop-drag item '(150 . 400) plan :floating-p t
                                                 :start '(300 . 200))
                                      plan nil nil :band-width 24 :floating-drawn-p t))
             (tile (drop-box-tile proposal plan)))
        (is-proposal proposal :float nil nil nil)
        (when tile
          (is (equal '(250 300) (cddr (rect-form tile)))
              "~A floats at ~S" item (rect-form tile)))))))

(test drop-proposal-plain-float-edge-is-beside-not-band
  ;; Same float tile (250 150 500 300): (740 . 300) is 10px inside its right edge, within BAND-WIDTH.
  (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area* :history '(a)
                               :style (barred-style)
                               :floating '((f (1/4 1/4 1/2 1/2)))))
         (point '(740 . 300)))
    (is-proposal (drop-proposal (drop-drag 'a point plan) plan nil nil
                                :band-width 24 :floating-drawn-p t)
                 :beside 'f :right 'f)))

(test band-on-the-right-edge-of-a-nested-column
  ;; band-plan: B's tile is (490 0 490 300), its parent column content (490 0 490 600); right edge x=980.
  (let* ((plan (band-plan))
         (parent (tree-container-of (plan-tree plan) 'b))
         (tile (drop-tile-rect plan 'b))
         (right (+ (rect-x tile) (rect-width tile)))
         (y (+ (rect-y tile) (floor (rect-height tile) 2))))
    (is (equal '(490 0 490 300) (rect-form tile)) "fixture: B's tile")
    (is-proposal
     (drop-proposal (drop-drag 'a (cons (- right 10) y) plan) plan nil nil
                    :band-width 24 :floating-drawn-p t)
     :band parent :right 'b)
    (is-proposal
     (drop-proposal (drop-drag 'a (cons (- right 25) y) plan) plan nil nil
                    :band-width 24 :floating-drawn-p t)
     :beside 'b :right 'b)))

(test band-on-the-top-edge-of-a-titled-tile
  ;; band-plan: B's tile top y=0 equals the parent content top; its title bar box is (498 8 474 20), so band-width 32 clears it.
  (let* ((plan (band-plan))
         (parent (tree-container-of (plan-tree plan) 'b))
         (tile (drop-tile-rect plan 'b))
         (x (+ (rect-x tile) (floor (rect-width tile) 2)))
         (top (rect-y tile)))
    (is (equal '(490 0 490 300) (rect-form tile)) "fixture: B's tile")
    (is-proposal
     (drop-proposal (drop-drag 'a (cons x (+ top 5)) plan) plan nil nil
                    :band-width 32 :floating-drawn-p t)
     :band parent :top 'b)
    (is-proposal
     (drop-proposal (drop-drag 'a (cons x (+ top 33)) plan) plan nil nil
                    :band-width 32 :floating-drawn-p t)
     :beside 'b :top 'b)))

;;; SL-040 PHASE-03: the hint box (VT-3)

(test hint-box-equals-item-rect-in-the-evaluated-dropped-plan
  ;; (share-h a b): B's tile is (500 0 500 600); (520 . 300) is 20px inside its left edge.
  (let* ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style)))
         (drag (drop-drag 'a '(520 . 300) plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (recorded-inputs plan)))
    (is-proposal proposal :beside 'b :left 'b)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (let* ((shown (shown-plan (plan-inputs-with inputs :tree tree* :floating floating*)))
             (item (resolved-item tree* floating* 'a))
             (expected (orrery.model::shown-item-rect
                        shown (placed-bars shown) item)))
        (is-true expected "fixture: the dropped A shows")
        (is (equal (rect-form expected)
                   (rect-form (dropped-hint drag inputs proposal))))))))

(test hint-box-answers-the-joined-groups-rect-for-a-hidden-tab
  ;; (share-h a b c) titled with history (b a): A joins onto B's title, (500 . 18), and
  ;; the history keeps B active, so A lands as a hidden tab of (tabbed b a).
  (let* ((plan (barred-plan '(share-h () a b c) :history '(b a)
                            :style (barred-style :title-bars t)))
         (point (bar-press-point plan 'b))
         (drag (drop-drag 'a point plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (recorded-inputs plan)))
    (is-proposal proposal :join 'b nil 'b)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (let ((shown (shown-plan (plan-inputs-with inputs :tree tree* :floating floating*))))
        (is-false (orrery.model::shown-item-rect
                   shown (placed-bars shown)
                   (resolved-item tree* floating* 'a))
                  "fixture: A lands as a hidden tab")))
    (let ((hint (dropped-hint drag inputs proposal)))
      (is-true hint)
      (when hint
        (is (equal '(0 0 500 600) (rect-form hint))
            "the visible rect of the tabbed group A joined")))))

(test hint-box-answers-the-groups-rect-for-an-edge-drop-that-lands-hidden
  ;; (run-h (:column-rule tabbed) a b), history (b a): A dropped on B's top edge
  ;; joins (tabbed a b) with B still active, so A lands as a hidden tab.
  (let* ((plan (barred-plan '(run-h (:width 1/2 :column-rule tabbed) a b)
                            :history '(b a)))
         (tile (drop-tile-rect plan 'b))
         (point (cons (+ (rect-x tile) (floor (rect-width tile) 2))
                      (+ (rect-y tile) (floor (rect-height tile) 4))))
         (drag (drop-drag 'a point plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (plan-inputs-with (recorded-inputs plan)
                                   :camera (origin-camera))))
    (is-proposal proposal :beside 'b :top 'b)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is-tree '(run-h (:width 1/2 :column-rule tabbed) (tabbed () a b)) tree*)
      (let* ((shown (shown-plan (plan-inputs-with inputs :tree tree* :floating floating*)))
             (group (tree-container-of tree* 'a))
             (expected (orrery.model::shown-item-rect shown (placed-bars shown) group)))
        (is-false (orrery.model::shown-item-rect
                   shown (placed-bars shown)
                   (resolved-item tree* floating* 'a))
                  "fixture: A lands as a hidden tab")
        (is-true expected "fixture: the tabbed group A landed in shows")
        (let ((hint (dropped-hint drag inputs proposal)))
          (is (equal (and expected (rect-form expected))
                     (and hint (rect-form hint)))
              "the visible rect of the group A landed in")))))
  ;; The same drop with C fullscreen: the landing is hidden, so no hint.
  (let* ((plan (marked-plan '(run-h (:width 1/2 :column-rule tabbed) a b c)
                            '((c :fullscreen :on)) :history '(c b a)
                            :area *wide-area* :style (padded-style)))
         (tile (drop-tile-rect plan 'b))
         (point (cons (+ (rect-x tile) (floor (rect-width tile) 2))
                      (+ (rect-y tile) (floor (rect-height tile) 4))))
         (drag (drop-drag 'a point plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (plan-inputs-with
                  (recorded-inputs
                   plan (make-zoom-inputs (requesting '(c . :fullscreen))
                                          *output-rect*))
                  :camera (origin-camera))))
    (is-proposal proposal :beside 'b :top 'b)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'a proposal)
      (is-true applied-p)
      (is-tree '(run-h (:width 1/2 :column-rule tabbed) (tabbed () a b) c) tree*)
      (let ((shown (shown-plan (plan-inputs-with inputs :tree tree* :floating floating*))))
        (is-false (orrery.model::shown-item-rect
                   shown (placed-bars shown)
                   (resolved-item tree* floating* 'a))
                  "fixture: A lands as a hidden tab")))
    (is-false (dropped-hint drag inputs proposal)
              "a landing a fullscreen tile hides has no hint")))

(test hint-box-answers-a-groups-rect-only-by-the-stacked-trait
  ;; OVERLAY without the trait: A is hidden in the group that shows B, and nothing says
  ;; that the group's box is where A is.
  (with-rule-traits (('overlay :weightless-p t :collapses t))
    (let* ((plan (barred-plan '(run-h (:column-rule overlay) a b) :history '(b a)))
           (inputs (plan-inputs-with (recorded-inputs plan) :camera (origin-camera)))
           (proposal (proposal :beside :target 'b :where :bottom :window 'b))
           (tree (dropped (plan-tree plan) (plan-floating plan) 'a proposal))
           (shown (shown-plan (plan-inputs-with inputs :tree tree))))
      (is-tree '(run-h (:column-rule overlay) (overlay () b a)) tree)
      (is-true (orrery.model::shown-item-rect shown (placed-bars shown)
                                              (tree-container-of tree 'a))
               "fixture: the group shows")
      (is-false (dropped-hint (drop-drag 'a '(100 . 300) plan) inputs proposal)))))

(test hint-box-is-nil-when-the-drop-is-refused
  ;; A proposal whose target is missing: DROPPED applies nothing, so there is no landing rect.
  (let* ((plan (barred-plan '(share-h () a b) :history '(a) :style (barred-style)))
         (drag (drop-drag 'a '(520 . 300) plan))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (recorded-inputs plan))
         (proposal (proposal :beside :target 'missing :where :left)))
    (is-false (nth-value 2 (dropped tree floating 'a proposal))
              "fixture: the missing target refuses the drop")
    (is-false (dropped-hint drag inputs proposal)
              "a refused drop has no hint box")))

(test float-proposal-box-keeps-the-grab-offset-clamped-and-moves-in-the-area-clamp
  ;; Contract for existing drop-proposal :float. (share-h a b) under BARRED-STYLE:
  ;; A's shown rect is (8 8 484 584), so a grab at (358 . 58) is 350 px right of its
  ;; left edge and 50 px below its top. The remembered box (1/4 1/4 6/25 1/2) is
  ;; 240x300 in *WIDE-AREA*. The offset is clamped to the 240 px width: an unclamped
  ;; offset of 350 would put the box at x 8, right edge 248, leaving the pointer 110 px
  ;; outside it; clamped to 240 the box starts at 358 - 240 = 118 with its right edge
  ;; on the pointer.
  (let* ((style (barred-style))
         (plan (barred-plan '(share-h () a b) :history '(a) :style style))
         (remembered (rect 1/4 1/4 6/25 1/2)))
    (flet ((proposal (point &key (start '(358 . 58)))
             (drop-proposal (drop-drag 'a point plan :floating-p t :start start)
                            plan nil nil :band-width 24 :remembered remembered
                            :floating-drawn-p t)))
      (let* ((start '(358 . 58))
             (proposal (proposal start :start start))
             (tile (drop-box-tile proposal plan)))
        (is-proposal proposal :float nil nil nil)
        (is-true tile "a :float proposal has a box")
        (when tile
          (is (equal '(118 8 240 300) (rect-form tile)) "the clamped grab offset")
          (is (= (car start) (+ (rect-x tile) (rect-width tile)))
              "the pointer sits at the box's right edge")
          (is (<= (rect-y tile) (cdr start) (+ (rect-y tile) (rect-height tile)))
              "and inside its height")))
      (let* ((point '(418 . 98))
             (proposal (proposal point))
             (tile (drop-box-tile proposal plan)))
        (is-proposal proposal :float nil nil nil)
        (when tile
          (is (equal '(178 48 240 300) (rect-form tile))
              "the box moves by the total motion 60, 40")))
      (let* ((point '(0 . 58))
             (proposal (proposal point))
             (tile (drop-box-tile proposal plan)))
        (is-proposal proposal :float nil nil nil)
        (when tile
          (is (equal '(-205 8 240 300) (rect-form tile))
              "the left area edge clamps the box, 32 px of its inset tile inside"))))))

(test hint-box-uses-a-maximised-items-zoomed-rect-not-its-rule-rect
  ;; PADDED-STYLE and *WIDE-AREA*: A runs from x 16 to 495 as a tile; maximised it
  ;; takes the padded area below its title at (16 10 972 576).
  (let* ((style (padded-style))
         (plan (marked-plan '(share-h () a b) '((a :maximized :on))
                            :history '(a) :area *wide-area* :style style))
         (drag (drop-drag 'a '(520 . 300) plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (inputs (recorded-inputs plan (make-zoom-inputs (requesting '(a . :maximized))
                                                          *output-rect*))))
    (is-proposal proposal :beside 'b :left 'b)
    (let ((hint (dropped-hint drag inputs proposal)))
      (is-true hint "a maximised ITEM has a hint")
      (when hint
        (is (equal '(16 10 972 576) (rect-form hint)) "A's zoomed rect")
        (is (not (equal '(16 10 479 576) (rect-form hint)))
            "not A's rule rect")))))

(test hint-box-is-nil-when-a-fullscreen-tile-hides-the-landing
  ;; (share-h a b c) under PADDED-STYLE, A marked fullscreen in history (a). C drops
  ;; beside B at (500 . 300) in the rule plan; shown with the fullscreen request,
  ;; A fills *OUTPUT-RECT* and C's landing is hidden.
  (let* ((style (padded-style))
         (plan (marked-plan '(share-h () a b c) '((a :fullscreen :on))
                            :history '(a) :area *wide-area* :style style))
         (drag (drop-drag 'c '(500 . 300) plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (recorded-inputs plan (make-zoom-inputs (requesting '(a . :fullscreen))
                                                          *output-rect*))))
    (is-proposal proposal :beside 'b :left 'b)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating 'c proposal)
      (is-true applied-p)
      (let ((shown (shown-plan (plan-inputs-with inputs :tree tree* :floating floating*))))
        (is-false (orrery.model::shown-item-rect
                   shown (placed-bars shown)
                   (resolved-item tree* floating* 'c))
                  "fixture: the fullscreen A hides C's landing")))
    (is-false (dropped-hint drag inputs proposal)
              "a landing a fullscreen tile hides has no hint")))

(test hint-box-answers-a-folded-tiled-containers-strip-box-and-dropped-lands-it-beside
  ;; (share-h a (:minimised (share-v b c))) under BARRED-STYLE: the folded container's
  ;; strip is x 972..992. Dragged at (100 . 300) it goes beside A on the left, where
  ;; its strip box is (8 8 20 584).
  (let* ((plan (barred-plan '(share-h () a (:minimised (share-v () b c)))
                            :history '(a) :style (barred-style)))
         (container (tree-container-of (plan-tree plan) 'b))
         (drag (drop-drag container '(100 . 300) plan))
         (proposal (drop-proposal drag plan nil nil
                                  :band-width 24 :floating-drawn-p t))
         (tree (plan-tree plan))
         (floating (plan-floating plan))
         (inputs (recorded-inputs plan)))
    (is-proposal proposal :beside 'a :left 'a)
    (multiple-value-bind (tree* floating* applied-p)
        (dropped tree floating container proposal)
      (declare (ignore floating*))
      (is-true applied-p)
      (is-tree '(share-h () (:minimised (share-v () b c)) a) tree*))
    (let ((hint (dropped-hint drag inputs proposal)))
      (is-true hint)
      (when hint
        (is (equal '(8 8 20 584) (rect-form hint))
            "the folded container's strip box")))))


;;; The release's dependency windows (SL-040 PHASE-05)

(test proposal-windows-lists-the-proposal-s-window-target-and-join-anchor
  ;; A proposal depends on the window under the pointer, the windows its target
  ;; stands for (a container's tree, or a window itself), and a :join tab's
  ;; anchor in WHERE; :box and :float depend on none.
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (group (tree-container-of tree 'b)))
    (is (equal '(w) (proposal-windows (proposal :box :window 'w))))
    (is-false (proposal-windows (proposal :float)))
    (is (equal '(w b) (proposal-windows (proposal :beside :window 'w
                                                  :target 'b))))
    (is (equal '(w b c) (proposal-windows (proposal :band :window 'w
                                                    :target group))))
    (is (equal '(w b) (proposal-windows (proposal :join :window 'w
                                                  :target 'b))))
    (is (equal '(w b c) (proposal-windows (proposal :join :window 'w
                                                    :target 'b
                                                    :where '(:before c)))))))

;;; What a press with a modifier hits

(defparameter *fold-in-a-float* '(accordion () e (tabbed () c d))
  "A float that shows e over the strip of a folded group of c and d.")

(defun press-site-values (plan point)
  "(window strip), what PRESS-SITE answers for POINT in PLAN."
  (multiple-value-bind (window strip) (press-site plan point)
    (list window strip)))

(test press-site-acts-on-a-strip-in-a-float
  (let* ((fold (float-over-tiles-plan `((,*fold-in-a-float*)) :history '(e a)))
         (group (tree-container-of (bottom-float fold) 'c))
         (in-group (bar-press-point fold group))
         (bar (float-over-tiles-plan '(((share-v () c d) (:minimised :on)))
                                     :history '(a))))
    (loop for (case plan point window strip)
            in (list (list "a folded group" fold in-group 'c group)
                     (list "a float minimised to its bar" bar
                           (bar-press-point bar (bottom-float bar))
                           'c (bottom-float bar))
                     (list "the caption window closed"
                           (orrery.model::plan-without fold '(c)) in-group
                           'd group)
                     (list "the whole group closed"
                           (orrery.model::plan-without fold '(c d)) in-group
                           'e group))
          do (is (equal (list window strip) (press-site-values plan point))
                 "~A" case))))

(test press-site-answers-the-window-under-the-pointer-and-no-strip-elsewhere
  (let ((tabs (float-over-tiles-plan '(((tabbed () c d))) :history '(c a)))
        (titles (float-over-tiles-plan '(((share-h () c d))) :history '(c a)
                                       :style (barred-style :title-bars t)))
        (tiled (barred-plan '(accordion () a (tabbed () b c)) :history '(a)))
        (under (float-over-tiles-plan `((,*fold-in-a-float*) (g))
                                      :history '(g e a))))
    (loop for (case plan point window)
            in (list (list "a tab: the window shown" tabs
                           (bar-press-point tabs 'd) 'c)
                     (list "a title" titles (bar-press-point titles 'd) 'd)
                     (list "a folded group's strip among the tiles" tiled
                           (bar-press-point
                            tiled (tree-container-of (plan-tree tiled) 'b))
                           nil)
                     (list "a strip under another float" under
                           (bar-press-point
                            under (tree-container-of (bottom-float under) 'c))
                           'g))
          do (is (equal (list window nil) (press-site-values plan point))
                 "~A" case))))
