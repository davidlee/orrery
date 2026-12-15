;;;; Change events: the vocabulary, the snapshot event, the facts of contexts
;;;; and windows, and the ordering of one change. Pure: snapshots in, events
;;;; out. See design § From two snapshots to events.

(in-package #:orrery/tests)

(def-suite* events :in :unit)

(defun event-fact (event key)
  "The value of KEY in EVENT's facts."
  (getf (rest event) key))

(defun layout-changed (id containers)
  "The LAYOUT_CHANGED event for context ID, with CONTAINERS ((ID RULE) ...)."
  (list :layout-changed
        :context (context-said id)
        :containers (loop for (container-id rule) in containers
                          collect (list :id container-id :rule rule))))

(test every-event-in-the-table-has-a-pair
  "The table's names are the fixture pairs' names and snapshot and stopping."
  (let ((names (mapcar #'first *event-table*))
        (covered (remove-duplicates
                  (mapcar (lambda (change) (first (third change)))
                          (event-changes (event-snapshot)))
                  :test #'eq)))
    (is (same-set-p names (append covered '(:snapshot :stopping)))
        "the table names ~S, the fixtures cover ~S" names covered)))

(test each-change-in-one-fact-sends-its-one-event
  "Each one-fact change sends exactly its one event."
  (let ((base (event-snapshot)))
    (dolist (change (event-changes base))
      (destructuring-bind (description snapshot expected) change
        (let ((actual (change-events base snapshot)))
          (is (equal (list expected) actual)
              "~A: expected ~S, got ~S" description (list expected) actual))))))

(test the-facts-of-an-event-are-the-tables
  "Every expected and answered event has the table's fields, in order, of their types."
  (let* ((base (event-snapshot))
         (changes (event-changes base))
         (events (append (mapcar #'third changes)
                         (loop for change in changes
                               append (change-events base (second change)))
                         (change-events nil base))))
    (dolist (event events)
      (is (event-of-the-table-p event)
          "~S is not the table's fields and types" event))))

(test the-first-change-is-one-snapshot-event
  "With NIL old, one snapshot event, from the run and the keyboard."
  (let* ((base (event-snapshot))
         (event (list
                 :snapshot
                 :started 1796629000000
                 :restored t
                 :config-loaded 1796629100000
                 :contexts (list (context-said "ctxb") (context-said "ctxa")
                                 (context-said "ctxc") (context-said "ctxd")
                                 (context-said "k3m9q2x"))
                 :windows (list (window-said 'a) (window-said 'b) (window-said 'c)
                                (window-said 'd) (window-said 'e) (window-said 'f)
                                (window-said 'h) (window-said 'g) (window-said 'p)
                                (window-said 'o))
                 :current (context-said "ctxa")
                 :focus (list :window (window-said 'a)
                              :context (context-said "ctxa")
                              :layer nil :locked nil)))
         (actual (change-events nil base)))
    (is (equal (list event) actual)
        "the base snapshot event: expected ~S, got ~S" (list event) actual)
    (let ((expected (cons :snapshot
                          (literal-with (rest event)
                                        '(:restored nil :config-loaded nil))))
          (actual (change-events
                   nil
                   (snapshot-with base
                                  :run (run-literal :restored nil
                                                    :config-loaded nil)))))
      (is (equal (list expected) actual)
          "a run not restored with no config load: expected ~S, got ~S"
          (list expected) actual))
    (let* ((focus (list :window nil :context nil :layer nil :locked nil))
           (expected (cons :snapshot
                           (literal-with (rest event) (list :focus focus))))
           (actual (change-events
                    nil
                    (snapshot-with base
                                   :keyboard (keyboard-literal :window nil
                                                               :context nil)))))
      (is (equal (list expected) actual)
          "a keyboard with no window and no context: expected ~S, got ~S"
          (list expected) actual))))

(test the-facts-of-a-context
  "A context's role, its nil name and its sequence position or nil for an overlay."
  (let* ((event (first (change-events nil (event-snapshot))))
         (contexts (event-fact event :contexts))
         (expected (list (context-said "ctxb") (context-said "ctxa")
                         (context-said "ctxc") (context-said "ctxd")
                         (context-said "k3m9q2x"))))
    (is (equal expected contexts)
        "the contexts: expected ~S, got ~S in ~S" expected contexts event)))

(test a-position-has-no-gap
  "Ordinals 2, 4 and 7 are positions 1, 2 and 3; a close and a rename renumber."
  (let* ((base (event-snapshot))
         (snapshot-event (first (change-events nil base)))
         (positions (mapcar (lambda (context) (getf context :position))
                            (event-fact snapshot-event :contexts))))
    (is (equal '(1 2 3 nil nil) positions)
        "the positions: expected ~S, got ~S in ~S"
        '(1 2 3 nil nil) positions snapshot-event)
    (let* ((new (without-event-context
                 (with-event-context base "ctxa" :name "post") "ctxb"))
           (events (change-events base new))
           (renamed (find :context-renamed events :key #'first))
           (closed (find :context-closed events :key #'first)))
      (is (equal (context-said "ctxa" :name "post" :position 1)
                 (event-fact renamed :context))
          "the renamed context: expected ~S, got ~S in ~S"
          (context-said "ctxa" :name "post" :position 1)
          (event-fact renamed :context) events)
      (is (equal (context-said "ctxb") (event-fact closed :context))
          "the closed context: expected ~S, got ~S in ~S"
          (context-said "ctxb") (event-fact closed :context) events))))

(test the-facts-of-a-window
  "A window's facts, its contexts in display order, and a nil title and app id."
  (let* ((base (event-snapshot))
         (event (first (change-events nil base)))
         (windows (event-fact event :windows))
         (window-of (lambda (id)
                      (find id windows
                            :key (lambda (window) (getf window :id))
                            :test #'equal))))
    (dolist (case (list (cons "wa" (window-said 'a))
                        (cons "wf" (window-said 'f))
                        (cons "wo" (window-said 'o))))
      (let ((actual (funcall window-of (car case))))
        (is (equal (cdr case) actual)
            "window ~A: expected ~S, got ~S in ~S"
            (car case) (cdr case) actual event)))
    (let* ((changed (with-event-window base 'a :title nil :app-id nil))
           (changed-event (first (change-events nil changed)))
           (window (find "wa" (event-fact changed-event :windows)
                         :key (lambda (window) (getf window :id))
                         :test #'equal)))
      (is (equal (window-said 'a :title nil :app-id nil) window)
          "nil title and app id: expected ~S, got ~S in ~S"
          (window-said 'a :title nil :app-id nil) window changed-event))))

(test opening-a-context-is-no-reorder
  "Opening or closing a context is no reorder; a reorder with an opening lists every sequence context."
  (let* ((base (event-snapshot))
         (opened (with-event-context-added base (new-context "ctxz" 5)))
         (ctxz (new-context-said "ctxz" 3))
         (actual (change-events base opened)))
    (is (equal (list (list :context-opened :context ctxz)) actual)
        "opening between two contexts: expected ~S, got ~S"
        (list (list :context-opened :context ctxz)) actual)
    (let ((actual (change-events opened base)))
      (is (equal (list (list :context-closed :context ctxz)) actual)
          "closing the opened context: expected ~S, got ~S"
          (list (list :context-closed :context ctxz)) actual)))
  (let* ((base (event-snapshot))
         (reordered (with-event-context-added
                     (with-event-context base "ctxa" :ordinal 1)
                     (new-context "ctxz" 9)))
         (expected (list
                    (list :context-opened
                          :context (new-context-said "ctxz" 4))
                    (list :contexts-reordered
                          :contexts '("ctxa" "ctxb" "ctxc" "ctxz"))))
         (actual (change-events base reordered)))
    (is (equal expected actual)
        "a reorder with an opening: expected ~S, got ~S" expected actual)))

(test a-window-moved-between-contexts
  "A floating window moved between contexts sends attached then detached, both with its new contexts."
  (let* ((base (event-snapshot))
         (new (with-floating (with-floating base "ctxa" 'g :present nil)
                             "ctxb" 'g))
         (expected (list
                    (list :window-attached
                          :window (window-said 'g :contexts '("ctxb"))
                          :context (context-said "ctxb"))
                    (list :window-detached
                          :window (window-said 'g :contexts '("ctxb"))
                          :context (context-said "ctxa"))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "moving g from ctxa to ctxb: expected ~S, got ~S" expected actual)))

(test an-opened-or-closed-window-is-not-attached-or-detached
  "Opening a floating window in two contexts, and closing one that floated in one, sends only opened or closed."
  (let* ((base (event-snapshot))
         (with-r (with-new-window base 'r))
         (opened (with-floating (with-floating with-r "ctxa" 'r) "ctxb" 'r))
         (opened-expected
           (list
            (list :window-opened
                  :window (window-said 'r :contexts '("ctxb" "ctxa")))))
         (actual (change-events base opened)))
    (is (equal opened-expected actual)
        "an opened window: expected ~S, got ~S" opened-expected actual))
  (let* ((base (event-snapshot))
         (closed (without-event-window
                  (with-floating base "ctxa" 'g :present nil) 'g))
         (expected (list (list :window-closed :window (window-said 'g))))
         (actual (change-events base closed)))
    (is (equal expected actual)
        "a closed window: expected ~S, got ~S" expected actual)))

(test a-window-held-by-a-closed-context-is-detached-from-it
  "Closing a context detaches its windows, and the context is as the old snapshot described it."
  (let* ((base (event-snapshot))
         (new (without-event-context base "ctxb"))
         (expected (list
                    (list :window-detached
                          :window (window-said 'e :contexts nil)
                          :context (context-said "ctxb"))
                    (list :window-detached
                          :window (window-said 'f :contexts '("ctxa" "ctxd"))
                          :context (context-said "ctxb"))
                    (list :context-closed :context (context-said "ctxb"))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "closing ctxb: expected ~S, got ~S" expected actual)))

(test a-detachment-describes-the-context-as-it-is-now
  "A window detached from a context still in the snapshot names its new facts."
  (let* ((base (event-snapshot))
         (new (with-floating
               (with-event-context-added
                (with-event-context base "ctxb" :name "chat")
                (new-context "ctxz" 1))
               "ctxb" 'f :present nil))
         (expected
           (list
            (list :context-opened :context (new-context-said "ctxz" 1))
            (list :context-renamed
                  :context (context-said "ctxb" :name "chat" :position 2))
            (list :window-detached
                  :window (window-said 'f :contexts '("ctxa" "ctxd"))
                  :context (context-said "ctxb" :name "chat" :position 2))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "detaching from renamed ctxb at a new position: expected ~S, got ~S"
        expected actual)))

(test the-order-within-one-kind
  "Windows and their attachments follow snapshot order and context display order."
  (let* ((base (event-snapshot))
         (new (with-event-context
               (with-event-context base "ctxa"
                                   :floating (mapcar #'child '(f p o)))
               "ctxb" :floating (mapcar #'child '(f p o))))
         (p-fact (window-said 'p :contexts '("ctxb" "ctxa" "k3m9q2x")))
         (o-fact (window-said 'o :contexts '("ctxb" "ctxa")))
         (expected
           (list
            (list :window-attached :window p-fact
                  :context (context-said "ctxb"))
            (list :window-attached :window p-fact
                  :context (context-said "ctxa"))
            (list :window-attached :window o-fact
                  :context (context-said "ctxb"))
            (list :window-attached :window o-fact
                  :context (context-said "ctxa"))
            (list :window-detached :window (window-said 'h :contexts nil)
                  :context (context-said "ctxa"))
            (list :window-detached :window (window-said 'g :contexts nil)
                  :context (context-said "ctxa"))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "one kind's order: expected ~S, got ~S" expected actual)))

(test the-order-within-one-kind-of-containers
  "Changed containers follow depth first, left to right, whatever their ids."
  (let* ((tree-of
           (lambda (rule)
             (flet ((box (id &rest items)
                      (container 'share-h :id id
                                 :children (mapcar #'child items))))
               (box "trunk"
                    (box "left1"
                         (box "mid01" (container rule :id "zzz9")))
                    (box "right1" (container rule :id "aaa1"))))))
         (base (event-snapshot))
         (old (with-event-context base "ctxb"
                                  :tree (funcall tree-of 'share-h)))
         (new (with-event-context old "ctxb"
                                  :tree (funcall tree-of 'share-v)))
         (expected
           (list (layout-changed "ctxb" '(("zzz9" share-v) ("aaa1" share-v)))))
         (actual (change-events old new)))
    (is (equal expected actual)
        "changed-container order: expected ~S, got ~S" expected actual)))

(test the-order-within-one-change
  "One pair of snapshots shows every event kind in the design's order, with old closed facts and new others."
  (let* ((base (event-snapshot))
         (base-a (event-context base "ctxa"))
         (base-b (event-context base "ctxb"))
         (base-d (event-context base "ctxd"))
         (base-e (event-context base "k3m9q2x"))
         (mint (event-mint))
         (ctxa (context-with base-a :ordinal 1))
         (ctxb (context-with base-b
                             :name "chat"
                             :tree (container-with-rule (live-context-tree base-b)
                                                        'share-h)
                             :floating (append (live-context-floating base-b)
                                               (list (child 'g)))))
         (ctxd (context-with base-d :floating '()))
         (ctxz (new-context "ctxz" 5 mint))
         (ctxw (new-context "ctxw" 8 mint))
         (new-windows
           (snapshot-windows
            (with-new-window
             (with-new-window
              (without-event-window
               (with-event-window
                (with-event-window
                 (with-event-window base 'a :title "a new title")
                 'b :title "b new title")
                'c :app-id "c new app"
                :attributes '(("role" . "changed")))
               'o)
              'r)
             's)))
         (new (snapshot-with
               base
               :contexts (list ctxb ctxa ctxz ctxw ctxd base-e)
               :windows new-windows
               :keyboard (keyboard-literal :window 'e :context "ctxb")
               :run (run-literal :config-loaded 1796629200000)))
         (events (change-events base new))
         (expected-events
           (list
            (list :config-loaded :config-loaded 1796629200000)
            (list :context-opened
                  :context (new-context-said "ctxz" 3))
            (list :context-opened
                  :context (new-context-said "ctxw" 4))
            (list :window-opened :window (window-said 'r))
            (list :window-opened :window (window-said 's))
            (list :context-renamed
                  :context (context-said "ctxb" :name "chat" :position 2))
            (list :contexts-reordered
                  :contexts '("ctxa" "ctxb" "ctxz" "ctxw"))
            (list :window-title
                  :window (window-said 'a :title "a new title"))
            (list :window-title
                  :window (window-said 'b :title "b new title"))
            (list :window-changed
                  :window (window-said 'c :app-id "c new app"
                                       :attributes '(("role" . "changed"))))
            (list :window-attached
                  :window (window-said 'g :contexts '("ctxa" "ctxb"))
                  :context (context-said "ctxb" :name "chat" :position 2))
            (list :window-detached
                  :window (window-said 'f :contexts '("ctxa" "ctxb"))
                  :context (context-said "ctxd"))
            (list :layout-changed
                  :context (context-said "ctxb" :name "chat" :position 2)
                  :containers (list (list :id "225" :rule 'share-h)))
            (list :window-closed :window (window-said 'o))
            (list :context-closed :context (context-said "ctxc"))
            (list :context-switched
                  :context (context-said "ctxb" :name "chat" :position 2))
            (list :focus
                  :window (window-said 'e)
                  :context (context-said "ctxb" :name "chat" :position 2)
                  :layer nil :locked nil))))
    (is (equal expected-events events)
        "the events: expected ~S, got ~S" expected-events events)))

(test changes-that-send-no-event
  "Each silent change is published but sends no event."
  (let ((base (event-snapshot)))
    (dolist (change (silent-changes base))
      (destructuring-bind (description snapshot) change
        (is-false (snapshot-equal base snapshot)
                  "~A: equal to the base" description)
        (let ((actual (change-events base snapshot)))
          (is (equal '() actual)
              "~A: expected no events, got ~S" description actual))))))

(test a-change-deep-in-a-tree-lists-one-container
  "A change to a container deep in a tree lists it alone, not the ancestors the edit rebuilds."
  (let* ((base (event-snapshot))
         (rule-change
           (with-event-context-tree
            base "ctxa"
            (lambda (tree) (tree-set-rule tree 'c 'share-h))))
         (weight-change
           (with-event-context-tree
            base "ctxa"
            (lambda (tree) (tree-set-weight tree 'c 2)))))
    (let ((actual (change-events base rule-change)))
      (is (equal (list (layout-changed "ctxa" '(("224" share-h)))) actual)
          "a rule change: expected one layout_changed, got ~S" actual))
    (let ((actual (change-events base weight-change)))
      (is (equal (list (layout-changed "ctxa" '(("224" share-v)))) actual)
          "a weight change: expected one layout_changed, got ~S" actual))))

(test each-part-of-a-container-counts
  "A container is listed for a change to its params, weights, children or a child; a moved window lists both."
  (let* ((base (event-snapshot))
         (tree (live-context-tree (event-context base "ctxa")))
         (old-tabbed (find-container tree "223"))
         (replacement (container (container-rule old-tabbed)
                                 :id "229"
                                 :params (container-params old-tabbed)
                                 :children (container-children old-tabbed)))
         (replacing (replant (lineage tree old-tabbed) replacement)))
    (labels ((check (description new expected)
               (let ((actual (change-events base new)))
                 (is (equal expected actual)
                     "~A: expected ~S, got ~S" description expected actual)))
             (edited (function)
               (with-event-context-tree base "ctxa" function)))
      (check "params"
             (edited (lambda (tree)
                       (tree-set-param tree :root :gap 2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "a child's weight"
             (edited (lambda (tree) (tree-set-weight tree 'a 2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "children in another order"
             (edited (lambda (tree) (tree-swap tree 'a :next)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "a child window replaced"
             (edited (lambda (tree)
                       (tree-insert (tree-remove-windows tree '(a)) 'o :first)))
             (list
              (list :window-attached
                    :window (window-said 'o :contexts '("ctxa"))
                    :context (context-said "ctxa"))
              (list :window-detached
                    :window (window-said 'a :contexts nil)
                    :context (context-said "ctxa"))
              (layout-changed "ctxa" '(("222" share-h)))))
      (check "a child container replaced"
             (with-event-context base "ctxa" :tree replacing)
             (list (layout-changed "ctxa"
                                   '(("222" share-h) ("229" tabbed)))))
      (check "a window moved between containers"
             (edited (lambda (tree)
                       (tree-insert (tree-remove-windows tree '(b))
                                    'b '(:after c))))
             (list (layout-changed "ctxa"
                                   '(("223" tabbed) ("224" share-v))))))))

(test a-window-opened-in-a-known-context
  "A window opened in a context's tree sends window_opened then layout_changed; no attach."
  (let* ((base (event-snapshot))
         (with-r (with-new-window base 'r))
         (opened
           (list :window-opened
                 :window (window-said 'r :contexts '("ctxb")))))
    (let* ((new (with-event-context-tree
                 with-r "ctxb"
                 (lambda (tree) (tree-insert tree 'r :last))))
           (expected (list opened
                           (layout-changed "ctxb" '(("225" tabbed)))))
           (actual (change-events base new)))
      (is (equal expected actual)
          "into the root: expected ~S, got ~S" expected actual))
    (let* ((new (with-event-context-tree
                 with-r "ctxb"
                 (lambda (tree)
                   (stamp-ids (tree-insert tree 'r '(:beside e :bottom))
                              (event-mint)))))
           (expected
             (list opened
                   (layout-changed
                    "ctxb" '(("225" tabbed) ("229" share-v)))))
           (actual (change-events base new)))
      (is (equal expected actual)
          "into a new container: expected ~S, got ~S" expected actual))))

(test a-new-context-sends-no-layout
  "A new context's tree is not compared: opening it sends context_opened and window_opened only."
  (let* ((base (event-snapshot))
         (with-r (with-new-window base 'r))
         (ctxz (live-context-of
                (list :id "ctxz" :ordinal 9 :tree '(tabbed () r))
                6 (event-mint)))
         (new (with-event-context-added with-r ctxz))
         (expected
           (list
            (list :context-opened
                  :context (new-context-said "ctxz" 4))
            (list :window-opened
                  :window (window-said 'r :contexts '("ctxz")))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "expected ~S, got ~S" expected actual)))

(test a-container-that-left-is-shown-only-by-its-parent
  "Removing a nested container detaches its windows and lists only the root."
  (let* ((base (event-snapshot))
         (new (with-event-context-tree
               base "ctxa"
               (lambda (tree) (tree-remove-windows tree '(b c d)))))
         (expected
           (list
            (list :window-detached
                  :window (window-said 'b :contexts nil)
                  :context (context-said "ctxa"))
            (list :window-detached
                  :window (window-said 'c :contexts nil)
                  :context (context-said "ctxa"))
            (list :window-detached
                  :window (window-said 'd :contexts nil)
                  :context (context-said "ctxa"))
            (layout-changed "ctxa" '(("222" share-h)))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "expected ~S, got ~S" expected actual)))

(test a-window-river-has-not-identified-has-no-event
  "A window with no facts has no window event; when its facts arrive it opens."
  (let* ((base (event-snapshot))
         (floating (with-floating base "ctxb" 'q))
         (in-tree (with-event-context-tree
                   base "ctxb"
                   (lambda (tree) (tree-insert tree 'q :last))))
         (known (with-new-window in-tree 'q))
         (q-opened
           (list :window-opened
                 :window (window-said 'q :contexts '("ctxb")))))
    (let ((actual (change-events base floating)))
      (is (equal '() actual)
          "a float with no facts: expected no events, got ~S" actual))
    (let* ((expected (list (layout-changed "ctxb" '(("225" tabbed)))))
           (actual (change-events base in-tree)))
      (is (equal expected actual)
          "in the tree: expected ~S, got ~S" expected actual))
    (let ((expected (change-events nil base))
          (actual (change-events nil in-tree)))
      (is (equal expected actual)
          "the snapshot event with a window with no facts: expected ~S, got ~S"
          expected actual))
    (let* ((expected (list q-opened))
           (actual (change-events in-tree known)))
      (is (equal expected actual)
          "when its facts arrive: expected ~S, got ~S" expected actual))))

(test changes-in-two-contexts-give-two-layout-changed-events
  "Two contexts changed at once give one layout_changed each, in display order."
  (let* ((base (event-snapshot))
         (new (with-event-context-tree
               (with-event-context-tree
                base "ctxa"
                (lambda (tree) (tree-set-rule tree :root 'master-stack)))
               "ctxb"
               (lambda (tree) (tree-set-rule tree :root 'share-h))))
         (expected
           (list (layout-changed "ctxb" '(("225" share-h)))
                 (layout-changed "ctxa" '(("222" master-stack)))))
         (actual (change-events base new)))
    (is (equal expected actual)
        "expected ~S, got ~S" expected actual)))
