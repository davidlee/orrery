;;;; Change events: the vocabulary, the snapshot event, the facts of contexts
;;;; and windows, and the ordering of one change. Pure: snapshots in, events
;;;; out. See design § From two snapshots to events.

(in-package #:orrery/tests)

(def-suite* events :in :unit)

(defun event-fact (event key)
  "The value of KEY in EVENT's facts."
  (getf (rest event) key))

(defun layout-changed (id containers)
  "The LAYOUT_CHANGED event for context ID on DP-1, with CONTAINERS ((ID RULE) ...)."
  (list :layout-changed
        :context (context-said id)
        :output "DP-1"
        :containers (loop for (container-id rule) in containers
                          collect (list :id container-id :rule rule))))

(test every-event-in-the-table-has-a-pair
  "The table's names are the fixture pairs' names and snapshot and stopping."
  (let ((names (mapcar #'first *event-table*))
        (covered (remove-duplicates
                  (mapcan (lambda (change) (mapcar #'first (cddr change)))
                          (event-changes (event-snapshot)))
                  :test #'eq)))
    (is (same-set-p names (append covered '(:snapshot :stopping)))
        "the table names ~S, the fixtures cover ~S" names covered)))

(test each-change-in-one-fact-sends-its-events-and-no-other
  "Each one-fact change sends exactly its own event, after an outputs event when the
display shows something else."
  (let ((base (event-snapshot)))
    (dolist (change (event-changes base))
      (destructuring-bind (description snapshot . expected) change
        (let ((actual (change-events base snapshot)))
          (is (equal expected actual)
              "~A: expected ~S, got ~S" description expected actual))))))

(test the-facts-of-an-event-are-the-tables
  "Every expected and answered event has the table's fields, in order, of their types."
  (let* ((base (event-snapshot))
         (changes (event-changes base))
         (events (append (mapcan (lambda (change) (copy-list (cddr change))) changes)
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
                 :river-session nil
                 :config-loaded 1796629100000
                 :contexts (list (context-said "ctxb") (context-said "ctxa")
                                 (context-said "ctxc") (context-said "ctxd")
                                 (context-said "k3m9q2x"))
                 :windows (list (window-said 'a) (window-said 'b) (window-said 'c)
                                (window-said 'd) (window-said 'e) (window-said 'f)
                                (window-said 'h) (window-said 'g) (window-said 'p)
                                (window-said 'o))
                 :outputs (list (output-said))
                 :current (context-said "ctxa")
                 :current-since nil
                 :keymap (keymap-literal)
                 :focused-container (list :container (focused-container-literal))
                 :focus (list :window (window-said 'a)
                              :context (context-said "ctxa")
                              :layer nil :locked nil :since nil)
                 :tiers (list (list :tier :floats :shown t)
                              (list :tier :pinned :shown t)
                              (list :tier :pad :shown t))
                 :idle nil))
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
    (let* ((focus (list :window nil :context nil :layer nil :locked nil
                        :since nil))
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
         (base-b (event-context base "ctxb"))
         (base-d (event-context base "ctxd"))
         (minimised (with-minimised base "ctxa" 'a))
         (base-e (event-context (with-minimised base "k3m9q2x" 'p nil) "k3m9q2x"))
         (mint (event-mint))
         (ctxa (context-with (event-context minimised "ctxa") :ordinal 1))
         (ctxb (context-with base-b
                             :name "chat"
                             :tree (container-with-rule (only-tree base-b)
                                                        'share-h)
                             :floating (append (only-floating base-b)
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
               :keymap (keymap-literal :name 'other-mode)
               :run (run-literal :config-loaded 1796629200000)))
         (events (change-events base new))
         (expected-events
           (list
            (list :config-loaded :config-loaded 1796629200000)
            (list :context-opened
                  :context (new-context-said "ctxz" 3))
            (list :context-opened
                  :context (new-context-said "ctxw" 4))
            (outputs-changed (output-said :context "ctxb"))
            (list :window-opened :window (window-said 'r))
            (list :window-opened :window (window-said 's))
            (list :context-renamed
                  :context (context-said "ctxb" :name "chat" :position 2))
            (list :contexts-reordered
                  :contexts '("ctxa" "ctxb" "ctxz" "ctxw"))
            (list :window-title
                  :window (window-said 'a :title "a new title" :minimised '("ctxa")))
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
            (list :window-minimised
                  :window (window-said 'a :title "a new title" :minimised '("ctxa"))
                  :context (context-said "ctxa" :position 1)
                  :output "DP-1")
            (list :window-restored
                  :window (window-said 'p :minimised '())
                  :context (context-said "k3m9q2x")
                  :output "DP-1")
            (list :layout-changed
                  :context (context-said "ctxb" :name "chat" :position 2)
                  :output "DP-1"
                  :containers (list (list :id "225" :rule 'share-h)))
            (list :window-closed :window (window-said 'o))
            (list :context-closed :context (context-said "ctxc"))
            (list :context-switched
                  :context (context-said "ctxb" :name "chat" :position 2)
                  :since nil :lasted nil)
            (cons :keymap (keymap-literal :name 'other-mode))
            (list :focus
                  :window (window-said 'e)
                  :context (context-said "ctxb" :name "chat" :position 2)
                  :layer nil :locked nil :since nil :lasted nil))))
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

;;; Minimised windows (SL-036 PHASE-08). An event is written as (NAME WINDOW
;;; CONTEXT), and a window's fact as the ids of the contexts where it is minimised.

(defun suppression-told (old new)
  "The events between OLD and NEW as (NAME WINDOW-ID MINIMISED [CONTEXT-ID])."
  (loop for (name . facts) in (change-events old new)
        for window = (getf facts :window)
        for context = (getf facts :context)
        collect (list* name (getf window :id) (getf window :minimised)
                       (and context (list (getf context :id))))))

(defun tabbed-in-a (snapshot)
  "The id of the base snapshot's tabbed container, which holds b and (c d)."
  (container-id (tree-container-of (only-tree (event-context snapshot "ctxa")) 'b)))

(test a-minimised-container-gives-an-event-for-each-window
  "One event for each window that becomes suppressed or stops being so, whichever
item carries the mark."
  (let* ((base (event-snapshot))
         (tabbed (tabbed-in-a base))
         (folded (with-minimised base "ctxa" tabbed))
         (both (with-minimised folded "ctxa" 'c)))
    (flet ((told (name &rest windows)
             (loop for window in windows
                   collect (list name window
                                 (and (eq name :window-minimised) '("ctxa")) "ctxa"))))
      (is (equal (told :window-minimised "wb" "wc" "wd") (suppression-told base folded)))
      (is (equal (told :window-restored "wb" "wc" "wd") (suppression-told folded base)))
      (is (equal '() (suppression-told folded both))
          "a mark inside a minimised container")
      (is (equal '() (suppression-told both folded))
          "a window restored in a container that stays minimised")
      (is (equal (told :window-restored "wb" "wd")
                 (suppression-told both (with-minimised base "ctxa" 'c)))
          "the container restored around a minimised window"))))

(test a-window-that-arrives-minimised-gives-no-minimise-event
  "What opens, attaches, leaves or closes is told by that event alone, and the
window's fact says where it is minimised."
  (let* ((base (event-snapshot))
         (shaded (with-minimised base "ctxb" 'f)))
    (flet ((held (snapshot id window)
             (with-minimised (with-floating snapshot id window) id window)))
      (loop
        for (what old new . expected)
          in (list (list "opens" base (held (with-new-window base 'q) "ctxc" 'q)
                         '(:window-opened "wq" ("ctxc")))
                   (list "attaches" base (held base "ctxc" 'g)
                         '(:window-attached "wg" ("ctxc") "ctxc"))
                   (list "leaves" shaded (with-floating shaded "ctxb" 'f :present nil)
                         '(:window-detached "wf" () "ctxb"))
                   (list "moves" shaded
                         (with-floating (with-floating shaded "ctxb" 'f :present nil)
                           "ctxc" 'f)
                         '(:window-attached "wf" () "ctxc")
                         '(:window-detached "wf" () "ctxb"))
                   (list "closes" shaded
                         (without-event-window
                          (reduce (lambda (snapshot id)
                                    (with-floating snapshot id 'f :present nil))
                                  '("ctxa" "ctxb" "ctxd") :initial-value shaded)
                          'f)
                         '(:window-closed "wf" ("ctxb")))
                   (list "is in a context that closes" base
                         (without-event-context base "k3m9q2x")
                         '(:window-detached "wp" () "k3m9q2x")
                         '(:context-closed nil nil "k3m9q2x"))
                   (list "is in a context that opens"
                         (without-event-context base "k3m9q2x") base
                         '(:context-opened nil nil "k3m9q2x")
                         '(:window-attached "wp" ("k3m9q2x") "k3m9q2x")))
        do (is (equal expected (suppression-told old new))
               "a window that ~A: ~S" what (suppression-told old new))))))

(test a-window-is-told-for-each-context-where-it-is-minimised
  "The ids of the fact, and the events of one window, are in display order, and a
context that holds it open is in neither."
  (let* ((base (event-snapshot))
         (one (with-minimised base "ctxa" 'f))
         (two (with-minimised one "ctxb" 'f)))
    (is (equal '((:window-minimised "wf" ("ctxb" "ctxa") "ctxb")
                 (:window-minimised "wf" ("ctxb" "ctxa") "ctxa"))
               (suppression-told base two)))
    (is (equal '((:window-minimised "wf" ("ctxb" "ctxa") "ctxb"))
               (suppression-told one two)))
    (is (equal '((:window-restored "wf" ("ctxa") "ctxb")) (suppression-told two one)))))

;;; Zoom (IMP-159): what an occurrence shows, its marks over its client's
;;; requests; an event is written as (WINDOW CONTEXT ZOOM).

(defun zoom-told (old new)
  "The window_zoomed events from OLD to NEW, each as (window-id context-id zoom)."
  (loop for (name . facts) in (change-events old new)
        when (eq name :window-zoomed)
          collect (list (getf (getf facts :window) :id)
                        (getf (getf facts :context) :id)
                        (getf facts :zoom))))

(test a-zoom-ended-is-told-as-none
  (let ((zoomed (with-zoom-mark (event-snapshot) "ctxa" 'a :maximized :on)))
    (is (equal '(("wa" "ctxa" :none)) (zoom-told zoomed (event-snapshot))))
    (is (equal '(("wa" "ctxa" :none))
               (zoom-told zoomed (with-zoom-mark zoomed "ctxa" 'a :maximized :off)))
        "a mark turned off")))

(test a-mark-overrides-the-request-and-fullscreen-overrides-maximised
  (let* ((requested (with-event-window (event-snapshot) 'a :maximize-requested-p t))
         (both (with-event-window requested 'a :fullscreen-requested-p t)))
    (is (equal '(("wa" "ctxa" :fullscreen)) (zoom-told requested both)))
    (is (equal '(("wa" "ctxa" :none))
               (zoom-told requested
                          (with-zoom-mark requested "ctxa" 'a :maximized :off))))
    (is (null (zoom-told requested
                         (with-zoom-mark requested "ctxa" 'a :maximized :on)))
        "a mark that agrees with the request changes nothing")))

(test a-request-is-told-for-each-context-that-holds-the-window
  (let ((base (event-snapshot)))
    (is (equal '(("wf" "ctxb" :fullscreen) ("wf" "ctxa" :fullscreen)
                 ("wf" "ctxd" :fullscreen))
               (zoom-told base (with-event-window base 'f :fullscreen-requested-p t))))
    (let ((windows (event-fact (first (change-events
                                       nil (with-event-window base 'f :fullscreen-requested-p t)))
                               :windows)))
      (is (equal '("ctxb" "ctxa" "ctxd")
                 (getf (find "wf" windows :key (lambda (window) (getf window :id))
                                          :test #'string=)
                       :fullscreen))
          "the window's fact lists the contexts"))))

(test a-window-that-arrives-zoomed-gives-no-zoom-event
  (let* ((base (event-snapshot))
         (requested (with-event-window base 'g :fullscreen-requested-p t)))
    (is (null (zoom-told requested (with-floating requested "ctxc" 'g)))
        "attached already zoomed")
    (is (null (zoom-told base (with-new-window base 'q))) "opened")))

;;; Tiers (IMP-159): the current context's floats, the pinned layer and the pad.

(test switching-to-a-context-with-its-floats-hidden-tells-the-floats-tier
  (let* ((base (with-event-context (event-snapshot) "ctxb" :floats-shown-p nil))
         (contexts (snapshot-contexts base))
         (switched (snapshot-with base :contexts
                                  (cons (event-context base "ctxb")
                                        (remove (event-context base "ctxb") contexts)))))
    (is (equal `(,(outputs-changed (output-said :context "ctxb"))
                 (:context-switched :context-said)
                 (:tier-changed :tier :floats :shown nil))
               (mapcar (lambda (event)
                         (if (eq (first event) :context-switched)
                             '(:context-switched :context-said)
                             event))
                       (change-events base switched))))))

(test a-tiny-snapshot-shows-no-tier
  (is (equal '((:tier :floats :shown nil) (:tier :pinned :shown nil)
               (:tier :pad :shown nil))
             (getf (rest (first (change-events nil (snapshot-of :contexts nil :pad nil))))
                   :tiers))))

(test a-tree-copied-with-equal-widths-sends-no-event
  "Widths are compared by value: an equal tree of other objects sends nothing."
  (flet ((with-widths (tree window-width container-width)
           (tree-with-width (tree-with-width tree 'a window-width)
                            (find-container tree "223") container-width)))
    (let* ((base (event-snapshot))
           (tree (only-tree (event-context base "ctxa")))
           (wide (with-widths tree 1/2 5/2))
           (copied (deep-copied-tree wide))
           ;; set on the tree without widths, since an equal width set on a child
           ;; that has one keeps the old number, object and all
           (reread (with-widths (deep-copied-tree tree) (read-from-string "1/2")
                     (read-from-string "5/2"))))
      (is (equal (tree-form wide) (tree-form copied)) "the copy lost a width")
      (loop for new in (list copied reread)
            for events = (change-events (with-event-context base "ctxa" :tree wide)
                                        (with-event-context base "ctxa" :tree new))
            do (is (null events) "the copy sent ~S" events)))))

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
         (tree (only-tree (event-context base "ctxa")))
         (old-tabbed (find-container tree "223"))
         (replacement (container (container-rule old-tabbed)
                                 :id "229"
                                 :params (container-params old-tabbed)
                                 :children (container-children old-tabbed)))
         (replacing (replant (lineage tree old-tabbed) replacement)))
    (labels ((check (description new expected &optional (old base))
               (let ((actual (change-events old new)))
                 (is (equal expected actual)
                     "~A: expected ~S, got ~S" description expected actual)))
             (edited (function &optional (old base))
               (with-event-context-tree old "ctxa" function)))
      (check "params"
             (edited (lambda (tree)
                       (tree-set-param tree :root :gap 2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "a child's weight"
             (edited (lambda (tree) (tree-set-weight tree 'a 2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "a child's width"
             (edited (lambda (tree) (tree-with-width tree 'a 1/2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (check "a nested child's width, its weight other than 1"
             (edited (lambda (tree) (tree-with-width tree 'd 1/2)))
             (list (layout-changed "ctxa" '(("224" share-v)))))
      (check "the width of the child holding container 224"
             (edited (lambda (tree)
                       (tree-with-width tree (find-container tree "224") 1/2)))
             (list (layout-changed "ctxa" '(("223" tabbed)))))
      (check "the width of the child holding container 223"
             (edited (lambda (tree)
                       (tree-with-width tree (find-container tree "223") 1/2)))
             (list (layout-changed "ctxa" '(("222" share-h)))))
      (let ((wide (edited (lambda (tree) (tree-with-width tree 'a 1/3)))))
        (loop for (description width) in '(("an explicit width changed" 1/2)
                                           ("an explicit width cleared" nil))
              do (check description
                        (edited (lambda (tree) (tree-with-width tree 'a width)) wide)
                        (list (layout-changed "ctxa" '(("222" share-h))))
                        wide)))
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

;;; The wire

(defun field-json (name text)
  "The JSON text of field NAME holding the already-written JSON TEXT."
  (format nil "\"~A\":~A" name text))

(defun json-object-of (&rest fields)
  "The JSON text of an object with the already-written FIELD texts."
  (format nil "{~{~A~^,~}}" fields))

(defun json-array-of (&rest items)
  "The JSON text of an array with the already-written ITEM texts."
  (format nil "[~{~A~^,~}]" items))

(defun json-line (name ts &rest fields)
  "The JSON text of an event line named NAME, time text TS, no actor and FIELDS."
  (format nil "{\"event\":\"~A\",\"ts\":\"~A\",\"actor\":null~{,~A~}}"
          name ts fields))

(defun event-json (name &rest fields)
  "The JSON text of event NAME with FIELDS at the shared test instant."
  (apply #'json-line name "2026-12-15T16:41:07.312+11:00" fields))

(defun context-json (id name position role &optional (attributes "{}"))
  "The JSON text of a context whose literal parts are NAME, POSITION, ROLE and
ATTRIBUTES."
  (format nil "{\"id\":\"~A\",\"name\":~A,\"position\":~A,\"role\":\"~A\",\"attributes\":~A}"
          id name position role attributes))

(defun window-json (id app-id title identifier width height contexts attributes
                    &optional (minimised "[]") (fullscreen "[]") (maximised "[]")
                    (output (if (equal id "wa") "\"DP-1\"" "null")))
  "The JSON text of a window whose literal parts are APP-ID, TITLE, IDENTIFIER,
WIDTH, HEIGHT, CONTEXTS, ATTRIBUTES, MINIMISED, FULLSCREEN, MAXIMISED and OUTPUT, by
default the one WINDOW-SAID gives."
  (format nil "{\"id\":\"~A\",\"app_id\":~A,\"title\":~A,\"identifier\":~A,\"pid\":null,\"width\":~A,\"height\":~A,\"contexts\":~A,\"minimised\":~A,\"fullscreen\":~A,\"maximised\":~A,\"output\":~A,\"attributes\":~A,\"classifications\":{},\"classification_sources\":{}}"
          id app-id title identifier width height contexts minimised fullscreen
          maximised output attributes))

(defun outputs-json (&key (x 0) (y 0) (width 100) (height 100) (name "\"DP-1\"")
                       (description "\"Near\"") (context "\"ctxa\"") (held "false")
                       (pad "\"k3m9q2x\""))
  "The JSON text of the outputs field with one display, the focused one."
  (json-array-of
   (format nil "{\"name\":~A,\"description\":~A,\"x\":~D,\"y\":~D,\"width\":~D,\"height\":~D,\"context\":~A,\"held\":~A,\"focused\":true,\"pad\":~A}"
           name description x y width height context held pad)))

(defun container-json (id rule)
  "The JSON text of a container with ID and RULE, strings."
  (json-object-of (field-json "id" (format nil "~S" id))
                  (field-json "rule" (format nil "~S" rule))))

(defun tiers-json (floats pinned pad)
  "The JSON text of the tiers field, each tier shown when its argument is true."
  (json-array-of
   (json-object-of (field-json "tier" "\"floats\"") (field-json "shown" (if floats "true" "false")))
   (json-object-of (field-json "tier" "\"pinned\"") (field-json "shown" (if pinned "true" "false")))
   (json-object-of (field-json "tier" "\"pad\"") (field-json "shown" (if pad "true" "false")))))

(defun snapshot-line (snapshot &key (instant 1796629000000)
                                 (offset-at (constantly 0)))
  "The snapshot event line of SNAPSHOT at INSTANT with OFFSET-AT."
  (event-line (first (change-events nil snapshot)) instant offset-at))

(test event-line-for-each-event
  "Every change and stopping gives its exact line, keyed by description."
  (let* ((base (event-snapshot))
         (changes (event-changes base))
         (cases (append
                 (mapcar (lambda (change)
                           (list (first change)
                                 (first (last (change-events base (second change))))))
                         changes)
                 (list (list "stopping" '(:stopping)))))
         (a-json (window-json "wa" "\"a app\"" "\"a title\"" "\"a\"" "0" "0"
                              "[\"ctxa\"]" "{\"role\":\"scratch\"}"))
         (ctxa-json (context-json "ctxa" "\"mail\"" "2" "sequence"))
         (ctxb-json (context-json "ctxb" "null" "1" "sequence"))
         (expected
           (list
            (cons "outputs: held on the context it shows"
                  (event-json "outputs" (field-json "outputs" (outputs-json :held "true"))))
            (cons "outputs: moved"
                  (event-json "outputs" (field-json "outputs" (outputs-json :x 20 :y -10))))
            (cons "outputs: another size"
                  (event-json "outputs"
                              (field-json "outputs" (outputs-json :width 200 :height 50))))
            (cons "outputs: another description"
                  (event-json "outputs"
                              (field-json "outputs" (outputs-json :description "\"Far\""))))
            (cons "outputs: another connector"
                  (event-json "outputs"
                              (field-json "outputs" (outputs-json :name "\"DP-3\""))))
            (cons "outputs: another pad, shown"
                  (event-json "outputs"
                              (field-json "outputs" (outputs-json :pad "\"b8r5y3z\""))))
            (cons "outputs: disconnected"
                  (event-json "outputs" (field-json "outputs" "[]")))
            (cons "config-loaded"
                  (event-json "config_loaded"
                              (field-json "config_loaded"
                                          "\"2026-12-07T18:40:00.000+11:00\"")))
            (cons "context-opened"
                  (event-json "context_opened"
                              (field-json "context"
                                          (context-json "ctxz" "null" "4" "sequence"))))
            (cons "context-closed"
                  (event-json "context_closed"
                              (field-json "context"
                                          (context-json "ctxc" "\"web\"" "3" "sequence"))))
            (cons "context-renamed: a name"
                  (event-json "context_renamed"
                              (field-json "context"
                                          (context-json "ctxb" "\"chat\"" "1" "sequence"))))
            (cons "context-renamed: no name"
                  (event-json "context_renamed"
                              (field-json "context"
                                          (context-json "ctxa" "null" "2" "sequence"))))
            (cons "context-renamed: case"
                  (event-json "context_renamed"
                              (field-json "context"
                                          (context-json "ctxa" "\"Mail\"" "2" "sequence"))))
            (cons "context-changed"
                  (event-json "context_changed"
                              (field-json "context"
                                          (context-json "ctxa" "\"mail\"" "2" "sequence"
                                                        "{\"role\":\"work\"}"))))
            (cons "contexts-reordered"
                  (event-json "contexts_reordered"
                              (field-json "contexts" "[\"ctxa\",\"ctxb\",\"ctxc\"]")))
            (cons "window-opened"
                  (event-json "window_opened"
                              (field-json "window"
                                          (window-json "wq" "\"q app\"" "\"q title\""
                                                       "\"q\"" "0" "0"
                                                       "[]" "{}"))))
            (cons "window-closed"
                  (event-json "window_closed"
                              (field-json "window"
                                          (window-json "wo" "\"o app\"" "\"o title\""
                                                       "\"o\"" "0" "0"
                                                       "[]" "{}"))))
            (cons "window-title"
                  (event-json "window_title"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a new title\""
                                                       "\"a\"" "0" "0"
                                                       "[\"ctxa\"]" "{\"role\":\"scratch\"}"))))
            (cons "window-changed: app id"
                  (event-json "window_changed"
                              (field-json "window"
                                          (window-json "wa" "\"a new app\"" "\"a title\""
                                                       "\"a\"" "0" "0"
                                                       "[\"ctxa\"]" "{\"role\":\"scratch\"}"))))
            (cons "window-changed: attributes"
                  (event-json "window_changed"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0"
                                                       "[\"ctxa\"]" "{\"role\":\"notes\"}"))))
            (cons "window-changed: another display"
                  (event-json "window_changed"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0"
                                                       "[\"ctxa\"]" "{\"role\":\"scratch\"}"
                                                       "[]" "[]" "[]" "\"DP-2\""))))
            (cons "window-attached"
                  (event-json "window_attached"
                              (field-json "window"
                                          (window-json "wg" "\"g app\"" "\"g title\""
                                                       "\"g\"" "0" "0"
                                                       "[\"ctxa\",\"ctxc\"]" "{}"))
                              (field-json "context"
                                          (context-json "ctxc" "\"web\"" "3" "sequence"))))
            (cons "window-detached"
                  (event-json "window_detached"
                              (field-json "window"
                                          (window-json "wf" "\"f app\"" "\"f title\""
                                                       "\"f\"" "0" "0"
                                                       "[\"ctxa\",\"ctxd\"]" "{}"))
                              (field-json "context" ctxb-json)))
            (cons "window-minimised"
                  (event-json "window_minimised"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0" "[\"ctxa\"]"
                                                       "{\"role\":\"scratch\"}" "[\"ctxa\"]"))
                              (field-json "context" ctxa-json)
                              (field-json "output" "\"DP-1\"")))
            (cons "window-restored"
                  (event-json "window_restored"
                              (field-json "window"
                                          (window-json "wp" "\"p app\"" "\"p title\""
                                                       "\"p\"" "0" "0"
                                                       "[\"k3m9q2x\"]" "{}"))
                              (field-json "context"
                                          (context-json "k3m9q2x" "\"term\"" "null" "pad"))
                              (field-json "output" "\"DP-1\"")))
            (cons "window-zoomed: a tile marked"
                  (event-json "window_zoomed"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0" "[\"ctxa\"]"
                                                       "{\"role\":\"scratch\"}" "[]" "[]"
                                                       "[\"ctxa\"]"))
                              (field-json "context" ctxa-json)
                              (field-json "output" "\"DP-1\"")
                              (field-json "zoom" "\"maximised\"")))
            (cons "window-zoomed: a float marked"
                  (event-json "window_zoomed"
                              (field-json "window"
                                          (window-json "wf" "\"f app\"" "\"f title\""
                                                       "\"f\"" "0" "0"
                                                       "[\"ctxb\",\"ctxa\",\"ctxd\"]" "{}"
                                                       "[]" "[\"ctxa\"]"))
                              (field-json "context" ctxa-json)
                              (field-json "output" "\"DP-1\"")
                              (field-json "zoom" "\"fullscreen\"")))
            (cons "window-zoomed: a fullscreen request"
                  (event-json "window_zoomed"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0" "[\"ctxa\"]"
                                                       "{\"role\":\"scratch\"}" "[]"
                                                       "[\"ctxa\"]"))
                              (field-json "context" ctxa-json)
                              (field-json "output" "\"DP-1\"")
                              (field-json "zoom" "\"fullscreen\"")))
            (cons "window-zoomed: a maximise request"
                  (event-json "window_zoomed"
                              (field-json "window"
                                          (window-json "wa" "\"a app\"" "\"a title\""
                                                       "\"a\"" "0" "0" "[\"ctxa\"]"
                                                       "{\"role\":\"scratch\"}" "[]" "[]"
                                                       "[\"ctxa\"]"))
                              (field-json "context" ctxa-json)
                              (field-json "output" "\"DP-1\"")
                              (field-json "zoom" "\"maximised\"")))
            (cons "layout-changed"
                  (event-json "layout_changed"
                              (field-json "context" ctxb-json)
                              (field-json "output" "\"DP-1\"")
                              (field-json "containers"
                                          (json-array-of (container-json "225" "share-h")))))
            (cons "context-switched"
                  (event-json "context_switched" (field-json "context" ctxb-json)
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "tier-changed: floats"
                  (event-json "tier_changed" (field-json "tier" "\"floats\"")
                              (field-json "shown" "false")))
            (cons "tier-changed: pinned"
                  (event-json "tier_changed" (field-json "tier" "\"pinned\"")
                              (field-json "shown" "false")))
            (cons "tier-changed: pad hidden"
                  (event-json "tier_changed" (field-json "tier" "\"pad\"")
                              (field-json "shown" "false")))
            (cons "tier-changed: no pad"
                  (event-json "tier_changed" (field-json "tier" "\"pad\"")
                              (field-json "shown" "false")))
            (cons "idle: no input for a while"
                  (event-json "idle"
                              (field-json "idle" "true")
                              (field-json "since" "\"2026-12-07T18:40:00.000+11:00\"")
                              (field-json "lasted" "null")))
            (cons "keymap: another mode"
                  (event-json "keymap"
                              (field-json "name" "\"other-mode\"")
                              (field-json "exit" "\"sticky\"")
                              (field-json "cancel" "[\"F12\"]")
                              (field-json "passthrough" "false")
                              (field-json "doc" "\"A test mode.\"")))
            (cons "keymap: passthrough"
                  (event-json "keymap"
                              (field-json "name" "\"test-mode\"")
                              (field-json "exit" "\"sticky\"")
                              (field-json "cancel" "[]")
                              (field-json "passthrough" "true")
                              (field-json "doc" "\"A test mode.\"")))
            (cons "keymap: root"
                  (event-json "keymap"
                              (field-json "name" "\"*root-keymap*\"")
                              (field-json "exit" "null")
                              (field-json "cancel" "[]")
                              (field-json "passthrough" "false")
                              (field-json "doc" "null")))
            (cons "focused-container: another rule"
                  (event-json "focused_container"
                              (field-json "container"
                                          (container-json "r5t8w2z" "share-v"))))
            (cons "focused-container: none"
                  (event-json "focused_container" (field-json "container" "null")))
            (cons "focus: window"
                  (event-json "focus"
                              (field-json "window"
                                          (window-json "wb" "\"b app\"" "\"b title\""
                                                       "\"b\"" "0" "0"
                                                       "[\"ctxa\"]" "{}"))
                              (field-json "context" ctxa-json)
                              (field-json "layer" "false")
                              (field-json "locked" "false")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "focus: no window"
                  (event-json "focus"
                              (field-json "window" "null")
                              (field-json "context" ctxa-json)
                              (field-json "layer" "false")
                              (field-json "locked" "false")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "focus: context"
                  (event-json "focus"
                              (field-json "window" a-json)
                              (field-json "context" ctxb-json)
                              (field-json "layer" "false")
                              (field-json "locked" "false")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "focus: no context"
                  (event-json "focus"
                              (field-json "window" a-json)
                              (field-json "context" "null")
                              (field-json "layer" "false")
                              (field-json "locked" "false")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "focus: layer"
                  (event-json "focus"
                              (field-json "window" a-json)
                              (field-json "context" ctxa-json)
                              (field-json "layer" "true")
                              (field-json "locked" "false")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "focus: locked"
                  (event-json "focus"
                              (field-json "window" a-json)
                              (field-json "context" ctxa-json)
                              (field-json "layer" "false")
                              (field-json "locked" "true")
                              (field-json "since" "null")
                              (field-json "lasted" "null")))
            (cons "stopping" (event-json "stopping")))))
    (is (= (length cases) (length expected))
        "~D cases but ~D expected lines" (length cases) (length expected))
    (dolist (case cases)
      (destructuring-bind (description event) case
        (let ((line (cdr (assoc description expected :test #'equal))))
          (is (not (null line)) "no expected line for ~S" description)
          (when line
            (let ((actual (event-line event 1797313267312 (constantly 660))))
              (is (string= line actual)
                  "~A: expected ~S, got ~S" description line actual))))))
    (dolist (row *event-table*)
      (let ((name (first row)))
        ;; SNAPSHOT has its expected lines in the next test.
        (is (or (eq name :snapshot)
                (find name cases :key (lambda (case) (first (second case)))))
            "no expected line for ~S" name)))))

(test event-line-of-a-snapshot
  "A snapshot line is exact text, with an overlay, both attribute shapes and
a window with no title or app id; a snapshot of nothing is exact too."
  (let* ((base (event-snapshot))
         (windows (snapshot-windows base))
         (snapshot
           (snapshot-with
            base
            :run (run-literal :river-session "38-1042")
            :contexts (list (event-context base "ctxa")
                            (event-context base "ctxb")
                            (event-context base "ctxd"))
            :windows
            (list (cons 'a (facts-with
                            (cdr (assoc 'a windows))
                            :attributes '(("role" . "scratch") ("tags" "x" "y"))))
                  (cons 'b (facts-with (cdr (assoc 'b windows))
                                       :title nil :app-id nil)))))
         (a-json (window-json "wa" "\"a app\"" "\"a title\"" "\"a\"" "0" "0"
                              "[\"ctxa\"]"
                              "{\"role\":\"scratch\",\"tags\":[\"x\",\"y\"]}"))
         (ctxa-json (context-json "ctxa" "\"mail\"" "2" "sequence"))
         (line (snapshot-line snapshot))
         (expected
           (json-line
            "snapshot" "2026-12-07T07:36:40.000+00:00"
            (field-json "started" "\"2026-12-07T07:36:40.000+00:00\"")
            (field-json "restored" "true")
            (field-json "river_session" "\"38-1042\"")
            (field-json "config_loaded" "\"2026-12-07T07:38:20.000+00:00\"")
            (field-json "contexts"
                        (json-array-of
                         (context-json "ctxb" "null" "1" "sequence")
                         ctxa-json
                         (context-json "ctxd" "null" "null" "pinned")))
            (field-json "windows"
                        (json-array-of
                         a-json
                         (window-json "wb" "null" "null" "\"b\"" "0" "0"
                                      "[\"ctxa\"]" "{}")))
            (field-json "outputs" (outputs-json))
            (field-json "current" ctxa-json)
            (field-json "current_since" "null")
            (field-json "keymap"
                        (json-object-of
                         (field-json "name" "\"test-mode\"")
                         (field-json "exit" "\"sticky\"")
                         (field-json "cancel" "[\"F12\"]")
                         (field-json "passthrough" "false")
                         (field-json "doc" "\"A test mode.\"")))
            (field-json "focused_container"
                        (json-object-of
                         (field-json "container" (container-json "r5t8w2z" "share-h"))))
            (field-json "focus"
                        (json-object-of
                         (field-json "window" a-json)
                         (field-json "context" ctxa-json)
                         (field-json "layer" "false")
                         (field-json "locked" "false")
                         (field-json "since" "null")))
            (field-json "tiers" (tiers-json t t t))
            (field-json "idle" "null"))))
    (is (string= expected line)
        "the cut-down snapshot: expected ~S, got ~S" expected line))
  (let* ((snapshot (snapshot-of :contexts nil :windows nil :focus nil
                                :keyboard nil
                                :run (run-literal :restored nil
                                                  :config-loaded nil)))
         (line (snapshot-line snapshot))
         (expected
           (json-line
            "snapshot" "2026-12-07T07:36:40.000+00:00"
            (field-json "started" "\"2026-12-07T07:36:40.000+00:00\"")
            (field-json "restored" "false")
            (field-json "river_session" "null")
            (field-json "config_loaded" "null")
            (field-json "contexts" "[]")
            (field-json "windows" "[]")
            (field-json "outputs" (outputs-json :name "null" :description "null"
                                                :context "null" :pad "null"))
            (field-json "current" "null")
            (field-json "current_since" "null")
            (field-json "keymap" "null")
            (field-json "focused_container"
                        (json-object-of (field-json "container" "null")))
            (field-json "focus"
                        (json-object-of
                         (field-json "window" "null")
                         (field-json "context" "null")
                         (field-json "layer" "false")
                         (field-json "locked" "false")
                         (field-json "since" "null")))
            (field-json "tiers" (tiers-json nil nil nil))
            (field-json "idle" "null"))))
    (is (string= expected line)
        "the snapshot of nothing: expected ~S, got ~S" expected line)))

(test a-title-with-special-characters-is-one-line
  "A title with a quote, a tab, a newline and a non-ASCII letter round-trips."
  (let* ((title (format nil "a~Cq~C~C~C" #\" #\Tab #\Newline #\é))
         (line (snapshot-line (with-event-window (event-snapshot) 'a :title title)))
         (decoded (decoded-line line)))
    (is (not (find #\Newline line)))
    (is (not (find #\Tab line)))
    (is (equal title
               (field-of (array-list (gethash "windows" decoded))
                         "wa" "title")))))

(defun event-window-fields ()
  "The fields of an event's window, as *EVENT-TABLE* gives them."
  (let ((row (assoc :window-opened *event-table*)))
    (rest (second (assoc :window (rest row))))))

(defun is-the-querys-window (window query-windows)
  "Each field of an event's window in WINDOW, decoded, is that of its item among
QUERY-WINDOWS, the windows query's."
  (let* ((id (item-field window "id"))
         (item (find id query-windows
                     :key (lambda (item) (item-field item "id"))
                     :test #'string=)))
    (is (not (null item)) "no windows query item for ~S" id)
    (when item
      (dolist (field (event-window-fields))
        (let ((name (snake-case (first field))))
          (is (string= (encode-reply (item-field window name))
                       (encode-reply (item-field item name)))
              "window ~S field ~S differs: ~S vs ~S"
              id name (item-field window name) (item-field item name)))))))

(test the-window-fields-are-the-windows-querys
  "WINDOW's fields are the windows query's, less focused, and values agree."
  (let* ((window-fields (event-window-fields))
         (query-fields (remove "focused"
                               (entry-fields (shipped-entry "windows"))
                               :key (lambda (field) (snake-case (first field)))
                               :test #'string=))
         (signature (lambda (fields)
                      (mapcar (lambda (field)
                                (list (snake-case (first field))
                                      (snake-case (second field))))
                              fields))))
    (is (equal (funcall signature window-fields)
               (funcall signature query-fields))
        "the table's window fields ~S are not the query's ~S"
        window-fields query-fields)
    (let ((wm (query-world)))
      (mark-in-cell (cell-of wm) (window-by-id wm "x")
                    :minimised :on)
      (mark-in-cell (cell-of wm) (window-by-id wm "a")
                    :maximized :on)
      (setf (window-fullscreen-requested-p (window-by-id wm "x")) t)
      (dolist (window (wm-windows wm))
        (setf (window-identifier window)
              (format nil "river-~A" (window-id window))))
      (let ((window (find "a" (wm-windows wm)
                          :key #'window-id :test #'string=)))
        (setf (orrery.wm::window-title window) nil
              (orrery.wm::window-attributes window) '(("role" . "notes"))
              (orrery.wm::window-width window) 800
              (orrery.wm::window-height window) 600))
      (with-no-classifiers
        (define-toy-state)
        (write-k (window-by-id wm "b") "blocked")
        (orrery.wm::derive-classifications wm))
      (let* ((line (snapshot-line (state-snapshot wm)))
             (decoded (decoded-line line)))
        (let ((snapshot-windows (array-list (gethash "windows" decoded)))
              (query-windows (served-items wm "windows")))
          (is (= (length snapshot-windows) (length query-windows))
              "snapshot has ~D windows, the query ~D"
              (length snapshot-windows) (length query-windows))
          (dolist (window snapshot-windows)
            (is-the-querys-window window query-windows)))))))

;;; Classifications in the feed (SL-056)

(test window-opened-carries-a-classified-windows-maps
  (with-classifying-manage
    (define-toy-state)
    (let* ((a (identified-window "a" :identifier "river-a"))
           (wm (classifying-wm (list a) a)))
      (write-k a "blocked")
      (manage-sent wm)
      ;; a window river has not identified is in no snapshot
      (setf (window-identifier a) nil)
      (let ((before (state-snapshot wm)))
        (setf (window-identifier a) "river-a")
        (let ((opened (find :window-opened (change-events before (state-snapshot wm))
                            :key #'first)))
          (is (not (null opened)))
          (let ((window (gethash "window" (decoded-line
                                           (event-line opened 1796629000000
                                                       (constantly 0))))))
            (is (equal '(("toy-state" . "blocked"))
                       (object-alist (item-field window "classifications"))))
            (is (equal '(("toy-state" . "k"))
                       (object-alist (item-field window "classification_sources"))))
            (is-the-querys-window window (served-items wm "windows"))))))))

(test a-classification-change-alone-is-a-window-changed
  (let ((base (event-snapshot)))
    (dolist (field '(:classifications :classification-sources))
      (let ((changed (with-event-window base 'a field '(("toy-state" . "x")))))
        (is (not (snapshot-equal base changed)) "~S alone is equal" field)
        (is (equal '((:window-changed "wa"))
                   (mapcar (lambda (event)
                             (list (first event)
                                   (getf (getf (rest event) :window) :id)))
                           (change-events base changed)))
            "~S alone" field)))))

(test a-classification-change-saves-nothing
  (let* ((base (event-snapshot))
         (changed (with-event-window
                   base 'a :classifications '(("toy-state" . "x"))
                           :classification-sources '(("toy-state" . "k")))))
    (flet ((saved (snapshot)
             (with-output-to-string (stream)
               (encode-restart-state snapshot '(1) stream))))
      (is-true (same-saved-state-p base changed))
      (is (string= (saved base) (saved changed))))))

(test an-attribute-write-is-one-window-changed-with-its-classification
  (with-classifying-manage
    (define-toy-state)
    (multiple-value-bind (recorder calls) (publish-recorder)
      (let* ((a (identified-window "a" :identifier "river-a"))
             (wm (classifying-wm (list a) a)))
        (add-state-subscriber wm recorder)
        (manage-sent wm)
        (let ((published (call-count calls)))
          (manage-after-posting wm (lambda () (write-k a "blocked")))
          (is (= (1+ published) (call-count calls))))
        (destructuring-bind (old new) (first (last (funcall calls)))
          (let ((events (change-events old new)))
            (is (equal '(:window-changed) (mapcar #'first events)))
            (let ((window (getf (rest (first events)) :window)))
              (is (equal '(("k" . "blocked")) (getf window :attributes)))
              (is (equal '(("toy-state" . "blocked"))
                         (getf window :classifications)))
              (is (equal '(("toy-state" . "k"))
                         (getf window :classification-sources))))))))))

(test a-position-is-the-contexts-querys
  "A gap in the ordinals does not change a context's sequence position."
  (let* ((wm (query-world))
         (work (find-context wm "work")))
    (setf (orrery.wm::context-ordinal work) 7)
    (let ((sequence-ordinals
            (mapcar #'orrery.wm::context-ordinal (context-sequence wm)))
          (list-ordinals
            (mapcar #'orrery.wm::context-ordinal (orrery.wm::wm-contexts wm))))
      (is (some (lambda (a b) (> b (1+ a)))
                sequence-ordinals (rest sequence-ordinals))
          "the sequence ordinals ~S have no gap" sequence-ordinals)
      (is (not (equal list-ordinals sequence-ordinals))
          "the list ordinals ~S are in sequence order" list-ordinals))
    (let* ((line (snapshot-line (state-snapshot wm)))
           (decoded (decoded-line line))
           (contexts (array-list (gethash "contexts" decoded)))
           (places (lambda (items)
                     (mapcar (lambda (item)
                               (list (item-field item "id")
                                     (item-field item "position")))
                             items))))
      (is (equal (funcall places (served-items wm "contexts"))
                 (funcall places
                          (remove "sequence" contexts
                                  :key (lambda (item) (item-field item "role"))
                                  :test-not #'string=)))))))

(test focus-is-the-keyboard-not-the-history
  "The snapshot's focus is the keyboard, not the saved history's head."
  (let* ((snapshot (snapshot-with (event-snapshot)
                                  :focus '(("ctxb" "mana" e))
                                  :keyboard (keyboard-literal :window 'a
                                                              :context "ctxa")))
         (keyboard (snapshot-keyboard snapshot))
         (history-head (first (snapshot-focus snapshot))))
    (is (eq 'a (getf keyboard :window)))
    (is (not (eq (getf keyboard :window) (third history-head)))
        "the history head ~S is the keyboard window" history-head)
    (is (not (equal (getf keyboard :context) (car history-head)))
        "the history head ~S is in the keyboard context" history-head)
    (let* ((decoded (decoded-line (snapshot-line snapshot)))
           (focus (gethash "focus" decoded)))
      (is (equal "wa" (item-field (item-field focus "window") "id")))
      (is (equal "ctxa" (item-field (item-field focus "context") "id"))))))

(test a-time-is-local-with-its-offset
  "Time text is local wall time with its offset, to the millisecond."
  (dolist (case '((1797313267312 660 "2026-12-15T16:41:07.312+11:00")
                  (1797313267312 330 "2026-12-15T11:11:07.312+05:30")
                  (1797313267312 -180 "2026-12-15T02:41:07.312-03:00")
                  (1797313267312 -210 "2026-12-15T02:11:07.312-03:30")
                  (1797313267312 0 "2026-12-15T05:41:07.312+00:00")
                  (1797313267007 0 "2026-12-15T05:41:07.007+00:00")
                  (1797313267999 0 "2026-12-15T05:41:07.999+00:00")
                  (1 -180 "1969-12-31T21:00:00.001-03:00")
                  (1798759800000 120 "2027-01-01T01:30:00.000+02:00")
                  (1798763400000 -120 "2026-12-31T22:30:00.000-02:00")
                  (1835438400000 0 "2028-02-29T12:00:00.000+00:00")))
    (destructuring-bind (instant offset expected) case
      (let ((actual (time-text instant offset)))
        (is (string= expected actual)
            "~D at ~D: expected ~S, got ~S"
            instant offset expected actual)))))

(test each-time-in-a-line-has-its-own-offset
  "The ts, started and config_loaded times each use the offset of their instant."
  (let* ((snapshot (snapshot-of :contexts nil :windows nil :focus nil
                                :keyboard nil :run (run-literal)))
         (offset-at (lambda (instant)
                      (cond ((= instant 1797313267312) 660)
                            ((= instant 1796629000000) -180)
                            ((= instant 1796629100000) 330)
                            (t (error "unexpected instant ~S" instant)))))
         (line (snapshot-line snapshot
                              :instant 1797313267312
                              :offset-at offset-at))
         (expected
           (json-line
            "snapshot" "2026-12-15T16:41:07.312+11:00"
            (field-json "started" "\"2026-12-07T04:36:40.000-03:00\"")
            (field-json "restored" "true")
            (field-json "river_session" "null")
            (field-json "config_loaded" "\"2026-12-07T13:08:20.000+05:30\"")
            (field-json "contexts" "[]")
            (field-json "windows" "[]")
            (field-json "outputs" (outputs-json :name "null" :description "null"
                                                :context "null" :pad "null"))
            (field-json "current" "null")
            (field-json "current_since" "null")
            (field-json "keymap" "null")
            (field-json "focused_container"
                        (json-object-of (field-json "container" "null")))
            (field-json "focus"
                        (json-object-of
                         (field-json "window" "null")
                         (field-json "context" "null")
                         (field-json "layer" "false")
                         (field-json "locked" "false")
                         (field-json "since" "null")))
            (field-json "tiers" (tiers-json nil nil nil))
            (field-json "idle" "null"))))
    (is (string= expected line)
        "expected ~S, got ~S" expected line)))

(test the-first-unknown-event-name
  "Unknown names are checked against the table's wire names."
  (let ((names '("snapshot" "config_loaded" "context_opened"
                 "context_closed" "context_renamed" "context_changed"
                 "contexts_reordered" "outputs"
                 "window_opened" "window_closed" "window_title"
                 "window_changed" "window_attached" "window_detached"
                 "window_minimised" "window_restored" "window_zoomed"
                 "layout_changed" "context_switched" "tier_changed" "idle" "keymap"
                 "focused_container" "focus"
                 "stopping")))
    (is (= (length *event-table*) (length names)))
    (is (null (unknown-event nil)))
    (dolist (name names)
      (is (null (unknown-event (list name))) "~S is reported unknown" name))
    (is (equal "window-title" (unknown-event (list "window-title")))
        "a hyphenated name is not known")
    (is (equal "Focus" (unknown-event (list "Focus")))
        "a capitalised name is not known")
    (is (equal "first-miss" (unknown-event '("focus" "first-miss" "second-miss")))
        "the first unknown name was not answered")))

(test wanted-event-p-selects-the-subscribed-events
  "A NIL subscription takes every event; snapshot and stopping always."
  (is (wanted-event-p '(:focus :window nil) nil))
  (is (wanted-event-p '(:focus :window nil) '("focus")))
  (is (wanted-event-p '(:window-title :window nil) '("window_title")))
  (is (not (wanted-event-p '(:window-title :window nil) '("focus"))))
  (is (not (wanted-event-p '(:focus :window nil) '("window_title"))))
  (is (not (wanted-event-p '(:focus :window nil)
                           '("window_title" "context_opened"))))
  (is (wanted-event-p '(:snapshot :started 0) '("focus")))
  (is (wanted-event-p '(:stopping) '("focus")))
  (is (wanted-event-p '(:snapshot :started 0) nil))
  (is (wanted-event-p '(:stopping) nil)))

;;; Context attributes in the events

(defparameter *context-attributes*
  '(("role" . "work") ("tags" "x" "y"))
  "A context attribute record with a string and a list value.")

(defun context-references (event)
  "Every context plist EVENT holds: its context fact, or a snapshot's contexts,
current and focus contexts."
  (if (eq (first event) :snapshot)
      (remove nil (append (event-fact event :contexts)
                          (list (event-fact event :current)
                                (getf (event-fact event :focus) :context))))
      (remove nil (list (event-fact event :context)
                        (getf (event-fact event :focus) :context)))))

(test context-attributes-are-part-of-event-facts
  "Every context reference of every event carries the context's attributes, and
they are a JSON object: verbatim keys and list values, {} when empty."
  (let* ((base (event-snapshot-with-attributes))
         (stated (event-attributes-of base))
         (events (append (change-events nil base)
                         (loop for (description snapshot) in (event-changes base)
                               ;; this change replaces ctxa's own record
                               unless (equal description "context-changed")
                                 append (change-events base snapshot))))
         (references (loop for event in events
                           append (context-references event))))
    (dolist (name '(:context-opened :context-closed :context-renamed
                    :layout-changed :window-attached :context-switched))
      (is (find name events :key #'first)
          "no ~S event to check" name))
    (is (< 20 (length references)))
    (dolist (reference references)
      (let ((id (getf reference :id)))
        (is (member :attributes reference) "no attributes in ~S" reference)
        (is (equal (cdr (assoc id stated :test #'equal))
                   (getf reference :attributes))
            "~S carries the wrong attributes" reference)))
    (let ((line (snapshot-line base)))
      (is (search (context-json "ctxa" "\"mail\"" "2" "sequence"
                                "{\"role\":\"work\",\"tags\":[\"x\",\"y\"]}")
                  line))
      (is (search (context-json "ctxb" "null" "1" "sequence") line)))))

(test context-changed-has-event-order
  "A metadata-only change gives one context_changed for the retained context;
with a rename and a reorder the order is renamed, changed, reordered; a rename
alone gives no change event."
  (let ((base (event-snapshot)))
    (is (equal (list (list :context-changed
                           :context (context-said
                                     "ctxa" :attributes *context-attributes*)))
               (change-events
                base (with-event-context base "ctxa"
                       :attributes *context-attributes*))))
    (is (equal '(:context-renamed)
               (mapcar #'first
                       (change-events base (with-event-context base "ctxa"
                                             :name "Mail")))))
    (is (equal '(:context-renamed :context-changed :contexts-reordered)
               (mapcar #'first
                       (change-events
                        base (with-event-context base "ctxa"
                               :name "Mail" :ordinal 1
                               :attributes *context-attributes*)))))
    (is (null (change-events
               base (with-event-context base "ctxa"
                      :attributes nil))))
    (is (null (change-events
               (with-event-context base "ctxa" :attributes *context-attributes*)
               (with-event-context base "ctxa"
                 :attributes (copy-tree *context-attributes*))))
        "equal records give no event")))

(defun attribute-write-events (wm context patch)
  "The events from merging PATCH into CONTEXT of WM: those between the snapshots
before and after, and whether the write answered true."
  (let* ((before (state-snapshot wm))
         (done (nth-value 1 (warnings-from
                             (lambda () (merge-context-attributes wm context patch))))))
    (values (change-events before (state-snapshot wm)) done)))

(test context-attribute-lifetime-events
  "Internal writes tell their lifetime effects: the new trailing blank opens
before the attributed context changes, a collected context closes with its old
facts, and equal or refused writes tell nothing."
  (let* ((wm (make-test-wm :minter (string-minter)))
         (first-context (trailing-context wm))
         (first-id (context-id first-context)))
    (multiple-value-bind (events done)
        (attribute-write-events wm first-context '(("k" . "v")))
      (is (eq t done))
      (is (equal '(:context-opened :context-changed) (mapcar #'first events)))
      (is (not (equal first-id (getf (event-fact (first events) :context) :id)))
          "the opened context is the new trailing blank")
      (is (equal '() (getf (event-fact (first events) :context) :attributes)))
      (is (equal first-id (getf (event-fact (second events) :context) :id)))
      (is (equal '(("k" . "v"))
                 (getf (event-fact (second events) :context) :attributes))))
    (is (null (attribute-write-events wm first-context '(("k" . "v"))))
        "an equal write tells nothing")
    (is (null (attribute-write-events wm first-context '(("k" . 1))))
        "a refused write tells nothing")
    (switch-to-context wm (trailing-context wm))
    (multiple-value-bind (events done)
        (attribute-write-events wm first-context '(("k" . nil)))
      (is (eq t done))
      (is (equal (list (list :context-closed
                             :context (list :id first-id :name nil :position 1
                                            :role :sequence
                                            :attributes '(("k" . "v")))))
                 events)
          "the collected context closes with its old facts, no change first"))))

(test a-held-windows-attribute-change-is-told-though-nothing-is-saved
  "The publish point tells window_changed for a window pending a hold, which the
restart file leaves out (SL-052)."
  (with-held-window (wm window now) ()
    (setf (window-identifier window) "river-h")
    (multiple-value-bind (recorder calls) (publish-recorder)
      (with-manage-config
        (add-state-subscriber wm recorder)
        (orrery.wm::publish-state wm)
        (setf (orrery.wm::window-attributes window) '(("role" . "notes")))
        (orrery.wm::publish-state wm))
      (is (= 2 (call-count calls)) "the change was not published")
      (destructuring-bind (old new) (first (last (funcall calls)))
        (is-true (live-window-facts-pending-hold-p
                  (cdr (assoc window (snapshot-windows new))))
                 "fixture: the window is not pending a hold")
        (is-true (same-saved-state-p old new) "the change would be saved")
        (is (equal '((:window-changed (("role" . "notes"))))
                   (mapcar (lambda (event)
                             (list (first event)
                                   (getf (getf (rest event) :window)
                                         :attributes)))
                           (change-events old new))))))))

;;; Linger: how long a focus and a current context have lasted (IMP-245)

(defun lingers-through (margin &rest steps)
  "The linger after each of STEPS, (FACT INSTANT) ..., in turn from none, with
MARGIN: the last one."
  (let ((linger nil))
    (loop for (fact instant) in steps
          do (setf linger (next-linger linger fact instant margin)))
    linger))

(test a-linger-is-carried-while-its-fact-holds
  "The first fact begins a linger, and the same fact later is that linger."
  (let ((linger (lingers-through 15 '(a 100))))
    (is (eql 100 (getf linger :since)))
    (is (null (linger-lasted linger)) "nothing came before the first")
    (is (eq linger (next-linger linger 'a 900 15)))))

(test another-fact-begins-a-linger-and-says-how-long-the-last-was
  (let ((linger (lingers-through 15 '(a 100) '(b 250))))
    (is (eql 250 (getf linger :since)))
    (is (eql 150 (linger-lasted linger)))))

(test a-return-within-the-margin-continues-the-linger
  "Back within the margin, the linger is the one left; the gap counts in it."
  (let ((back (lingers-through 15 '(a 100) '(b 250) '(a 265))))
    (is (eql 100 (getf back :since)) "a return at the margin continues")
    (is (eql 15 (linger-lasted back)) "the interruption lasted its own time")
    (is (eql 800 (linger-lasted (next-linger back 'b 900 15)))
        "the continued linger counts from its first beginning")))

(test a-return-after-the-margin-begins-again
  (is (eql 266 (getf (lingers-through 15 '(a 100) '(b 250) '(a 266)) :since))))

(test only-the-fact-before-is-remembered
  "A return by way of two other facts begins again, though within the margin."
  (is (eql 103 (getf (lingers-through 15 '(a 100) '(b 101) '(c 102) '(a 103))
                     :since))))

(test facts-compare-with-equal
  (let ((linger (lingers-through 15 (list (list :window 'a :locked nil) 100))))
    (is (eq linger (next-linger linger (list :window 'a :locked nil) 200 15)))))

(defun lingering-pair (changed instant)
  "The base snapshot with lingers from instant 1000, and CHANGED with those
moved on at INSTANT, margin 15."
  (let ((old (stamp-lingers nil (event-snapshot) 1000 15)))
    (values old (stamp-lingers old changed instant 15))))

(test the-snapshot-says-since-when
  (let* ((old (lingering-pair (event-snapshot) 4000))
         (event (first (change-events nil old))))
    (is (eql 1000 (getf (event-fact event :focus) :since)))
    (is (eql 1000 (event-fact event :current-since)))))

(test equal-states-keep-their-lingers
  (multiple-value-bind (old new) (lingering-pair (event-snapshot) 4000)
    (is (equal (snapshot-lingers old) (snapshot-lingers new)))
    (is (null (change-events old new)))))

(test a-focus-event-says-since-and-how-long-the-last-focus-lasted
  (multiple-value-bind (old new)
      (lingering-pair (snapshot-with (event-snapshot)
                                     :keyboard (keyboard-literal :window 'b))
                      4000)
    (let ((event (first (change-events old new))))
      (is (eq :focus (first event)))
      (is (eql 4000 (event-fact event :since)))
      (is (eql 3000 (event-fact event :lasted))))))

(test a-context-switch-says-since-and-how-long-the-last-context-lasted
  (multiple-value-bind (old new)
      (lingering-pair (second (assoc "context-switched"
                                     (event-changes (event-snapshot))
                                     :test #'string=))
                      4000)
    (let ((event (assoc :context-switched (change-events old new))))
      (is (eql 4000 (event-fact event :since)))
      (is (eql 3000 (event-fact event :lasted))))))

;;; Idleness (IMP-251)

(defun idleness-pair ()
  "The base snapshot with input since instant 1000, and the same with none since
5000."
  (let ((base (event-snapshot)))
    (values (snapshot-with base :idleness '(:idle nil :since 1000))
            (snapshot-with base :idleness '(:idle t :since 5000)))))

(test the-snapshot-says-whether-the-user-is-idle-and-since-when
  (is (equal '(:idle t :since 5000)
             (event-fact (first (change-events nil (nth-value 1 (idleness-pair))))
                         :idle))))

(test an-idle-event-says-how-long-the-last-spell-lasted
  (multiple-value-bind (busy idle) (idleness-pair)
    (is (equal '((:idle :idle t :since 5000 :lasted 4000)) (change-events busy idle)))
    (is (null (change-events idle idle)))))

(test idleness-does-not-end-a-linger
  (multiple-value-bind (busy idle) (idleness-pair)
    (let* ((old (stamp-lingers nil busy 1000 15))
           (new (stamp-lingers old idle 9000 15)))
      (is (not (snapshot-equal old new)))
      (is (equal (snapshot-lingers old) (snapshot-lingers new))))))

;;; The actor of a change (IMP-247)

(test the-user-wins-and-what-nobody-claimed-is-the-systems
  (is (equal '(:user :agent :application :system) *actors*))
  (is (eq :user (winning-actor '(:system :agent :user :application))))
  (is (eq :agent (winning-actor '(:application :agent :system))))
  (is (eq :application (winning-actor '(:application))))
  (is (eq :system (winning-actor '()))))

(test snapshots-that-differ-only-in-actor-are-equal
  (let ((base (event-snapshot)))
    (is (snapshot-equal base (snapshot-with base :actor :agent)))))

(test an-event-line-says-the-actor-it-is-given
  (is (string= (json-object-of (field-json "event" "\"stopping\"")
                               (field-json "ts" "\"2026-12-15T16:41:07.312+11:00\"")
                               (field-json "actor" "\"agent\""))
               (event-line '(:stopping) 1797313267312 (constantly 660) :agent))))

(test a-change-has-its-snapshots-actor-and-a-first-snapshot-none
  (let ((new (snapshot-with (event-snapshot) :actor :agent)))
    (is (eq :agent (change-actor (event-snapshot) new)))
    (is (null (change-actor nil new)))))

(test the-publish-point-stamps-the-winning-actor-and-forgets-the-notes
  (with-held-window (wm window now) ()
    (declare (ignorable window))
    (multiple-value-bind (recorder calls) (publish-recorder)
      (with-manage-config
        (add-state-subscriber wm recorder)
        (note-actor wm :agent)
        (note-actor wm :user)
        (orrery.wm::publish-state wm)
        (name-context wm (current-context wm) "renamed")
        (orrery.wm::publish-state wm))
      (is (equal '(:user :system)
                 (mapcar (lambda (call) (snapshot-actor (second call)))
                         (funcall calls)))))))

(test the-publish-point-stamps-the-lingers
  "A published snapshot says since when its focus and current context hold."
  (with-held-window (wm window now) ()
    (declare (ignorable window))
    (multiple-value-bind (recorder calls) (publish-recorder)
      (with-manage-config
        (add-state-subscriber wm recorder)
        (orrery.wm::publish-state wm))
      (let ((new (second (first (last (funcall calls))))))
        (is (integerp (getf (getf (snapshot-lingers new) :focus) :since)))
        (is (integerp (getf (getf (snapshot-lingers new) :context) :since)))))))

;;; What the screen says of a change: the context switched to, or a hold

(test a-context-switched-to-is-called-by-its-name-or-its-position
  (let ((base (event-snapshot)))
    (flet ((switched-to (id)
             (let ((context (event-context base id)))
               (snapshot-with base :contexts
                              (cons context (remove context (snapshot-contexts base)))))))
      (is (equal "web" (context-change-message base (switched-to "ctxc"))))
      (is (equal "1" (context-change-message base (switched-to "ctxb"))))
      (is (null (context-change-message base base)))
      (is (null (context-change-message nil base)) "a first state is no switch"))))

(defun two-monitor-events (&key near far)
  "EVENT-SNAPSHOT, whose current context is ctxa, \"mail\", on the monitor \"mana\", with a
second one \"manb\", they holding the contexts of the ids NEAR and FAR."
  (let ((base (event-snapshot)))
    (with-monitor (snapshot-with base :monitors (append (snapshot-monitors base)
                                                        (list (monitor-of (list :id "manb" :held far)))))
                  "mana" :held near)))

(test a-hold-and-its-end-are-told-in-place-of-the-context-s-name
  (loop for (label old new message)
          in `(("held" () (:far "ctxc") "web held")
               ("held, unnamed" () (:far "ctxb") "1 held")
               ("released" (:far "ctxc") () "web released")
               ("held, the context changing" () (:near "ctxc") "web held")
               ("released, the context changing" (:near "ctxb") () "1 released")
               ("held on another context" (:far "ctxc") (:far "ctxb") "1 held")
               ("held as before" (:far "ctxc") (:far "ctxc") nil))
        do (is (equal message
                      (context-change-message (apply #'two-monitor-events old)
                                              (apply #'two-monitor-events new)))
               "~A" label)))

(test a-hold-is-told-beside-an-ordinary-switch-only-when-it-changes
  (let* ((held (two-monitor-events :far "ctxb"))
         (web (event-context held "ctxc")))
    (is (equal "web" (context-change-message
                      held (snapshot-with held :contexts
                                          (cons web (remove web (snapshot-contexts held)))))))))

(test a-hold-is-named-as-its-context-is-now-or-was-when-it-is-gone
  (let ((held (two-monitor-events :far "ctxc"))
        (released (two-monitor-events)))
    (is (equal "www released"
               (context-change-message
                held (with-event-context released "ctxc" :name "www"))))
    (is (equal "web released"
               (context-change-message held (without-event-context released "ctxc"))))))

(test a-display-that-comes-goes-or-is-unplugged-tells-no-hold
  (let ((one (event-snapshot))
        (two (two-monitor-events :far "ctxc")))
    (is (null (context-change-message one two)) "it comes")
    (is (null (context-change-message two one)) "it goes")
    (is (null (context-change-message two (with-monitor two "manb" :connected-p nil)))
        "unplugged")
    (is (null (context-change-message
               (with-monitor two "manb" :connected-p nil)
               (with-monitor (without-event-context (with-monitor two "manb" :connected-p nil)
                                                    "ctxc")
                             "manb" :held nil)))
        "the context it holds is closed while it is unplugged")
    (is (null (context-change-message nil two)) "a first state")))

;;; Two monitors

(defun current-of (snapshot)
  "The id of the current context of SNAPSHOT, as its event says it."
  (getf (event-fact (first (change-events nil snapshot)) :current) :id))

(defun events-named (name events)
  (remove name events :key #'first :test-not #'eq))

(test the-current-context-is-the-one-the-focused-monitor-shows
  "A live-monitor's held context, else the first of the sequence; the focused monitor is the
first connected one, or when none is, the first with no host."
  (loop for (description monitors expected)
          in '(("it follows" (() (:id "manb" :held "ctxb")) "ctxa")
               ("it holds" ((:id "manb" :held "ctxb") ()) "ctxb")
               ("the one used last is away"
                ((:id "manb" :held "ctxb" :connected-p nil) ()) "ctxa")
               ("none is connected"
                ((:host "manb" :connected-p nil)
                 (:id "manb" :held "ctxb" :connected-p nil))
                "ctxb"))
        do (is (equal expected
                      (current-of (two-monitor-snapshot :monitors monitors)))
               "~A" description)))

(test unplugging-the-only-display-changes-no-current-context-and-no-tier
  (dolist (held '(nil "ctxb"))
    (let* ((plugged (snapshot-of :contexts '(() ())
                                 :monitors (list (list :held held :pad (pad-literal)))))
           (unplugged (with-monitor plugged "mana" :connected-p nil)))
      (is (equal (make-list 2 :initial-element (or held "ctxa"))
                 (list (current-of plugged) (current-of unplugged)))
          "held ~S" held)
      (is (equal (list (outputs-changed)) (change-events plugged unplugged))
          "held ~S" held))))

(test unplugging-the-only-display-of-a-wm-that-holds-it-gives-an-outputs-event-alone
  (with-manage-config
    (let* ((*default-rule* 'share-h)
           (wm (make-test-wm :outputs '(("DP-1" (0 0 100 100))) :contexts '((:name "web"))))
           (monitor (focused-monitor wm)))
      (hold wm "web" "DP-1")
      (let ((before (state-snapshot wm)))
        (setf (monitor-output monitor) nil)
        (let ((after (state-snapshot wm)))
          (is (equal (make-list 2 :initial-element (context-id (find-context wm "web")))
                     (list (current-of before) (current-of after))))
          (is (equal (list (outputs-changed)) (change-events before after))))))))

(test a-tile-floated-on-the-second-monitor-gives-a-layout-changed
  "On the second monitor, a change gives layout_changed, which names that one's display."
  (let* ((base (two-monitor-snapshot))
         (tree (cell-facts-tree (monitor-cell (event-context base "ctxa") "manb")))
         (floated (with-cell base "ctxa" "manb"
                    :tree (copied-tree tree (butlast (container-children tree)))
                    :floating (list (child 'c))))
         (events (change-events base floated)))
    (is (equal (list (list :layout-changed
                           :context (new-context-said "ctxa" 1)
                           :output "DP-2"
                           :containers (list (list :id (container-id tree) :rule 'share-h))))
               events))
    (is (every #'event-of-the-table-p events))))

(test no-subscriber-fails-on-a-change-on-the-second-monitor
  (with-subscriber-fixture (fixture queue)
    (let ((base (two-monitor-snapshot)))
      (change-queue-put queue (list 1796629000000 base
                                    (with-cell base "ctxa" "manb"
                                      :tree (tree-of '(share-h () c b)))))
      (change-queue-close queue :finishing)
      (multiple-value-bind (events report) (run-to-end fixture)
        (is (equal '("layout_changed" "stopping") (mapcar #'first events)))
        (is (equal "" report))))))

(test the-order-of-the-monitors-gives-no-mark-and-no-layout-event
  (let* ((base (with-zoom-mark (with-minimised (two-monitor-snapshot) "ctxa" 'b :on "manb")
                               "ctxa" 'a :fullscreen :on "mana"))
         (reordered (snapshot-with
                     base
                     :monitors (reverse (snapshot-monitors base))
                     :contexts (loop for context in (snapshot-contexts base)
                                     collect (context-with
                                              context
                                              :cells (reverse (live-context-cells context)))))))
    (is (equal '(:outputs) (mapcar #'first (change-events base reordered)))
        "the focus is on the other display, and nothing else is told")))

(test one-window-fullscreen-on-one-monitor-and-maximised-on-the-other
  (let* ((base (two-monitor-snapshot :far '(share-h () a)))
         (zoomed (with-zoom-mark (with-zoom-mark base "ctxa" 'a :fullscreen :on "mana")
                                 "ctxa" 'a :maximized :on "manb"))
         (events (change-events base zoomed)))
    (is (equal '(:fullscreen :maximised)
               (mapcar (lambda (event) (event-fact event :zoom))
                       (events-named :window-zoomed events))))
    (is (equal '(("ctxa") ("ctxa"))
               (let ((window (event-fact (first events) :window)))
                 (list (getf window :fullscreen) (getf window :maximised)))))
    (is (every #'event-of-the-table-p events))))

(test a-mark-changed-in-one-of-two-cells-sends-its-event-once
  (let* ((base (two-monitor-snapshot :far '(share-h () a)))
         (minimised (with-minimised base "ctxa" 'a :on "manb")))
    (loop for (name old new) in (list (list :window-minimised base minimised)
                                      (list :window-restored minimised base))
          do (let ((events (change-events old new)))
               (is (equal (list name) (mapcar #'first events)))
               (is (every #'event-of-the-table-p events))))
    (is (equal '("ctxa")
               (getf (event-fact (first (change-events base minimised)) :window)
                     :minimised)))
    (let ((both (with-minimised minimised "ctxa" 'a :on "mana")))
      (is (equal '(:window-minimised) (mapcar #'first (change-events minimised both))))
      (is (equal '(:window-minimised :window-minimised)
                 (mapcar #'first (change-events base both)))
          "an event for each cell that changed"))))

(test a-window-sent-to-the-contexts-other-monitor-is-neither-attached-nor-detached
  (let* ((base (two-monitor-snapshot))
         (sent (with-cell (with-cell base "ctxa" "mana" :tree (tree-of '(share-h ())))
                 "ctxa" "manb" :tree (tree-of '(share-h () b c a))))
         (names (mapcar #'first (change-events base sent))))
    (is (equal '(:layout-changed :layout-changed) names) "one for each cell that changed")))

(test a-monitor-that-comes-with-its-cells-gives-an-outputs-event-alone
  (let* ((two (two-monitor-snapshot :far '(share-h ())))
         (one (snapshot-with
               two
               :monitors (list (first (snapshot-monitors two)))
               :contexts (loop for context in (snapshot-contexts two)
                               collect (context-with
                                        context
                                        :cells (list (first (live-context-cells context))))))))
    (is (equal '(:outputs) (mapcar #'first (change-events one two))))))

(test a-cell-that-comes-with-windows-is-told-with-all-its-containers
  "A display that is new gets a window in the change it comes in."
  (let* ((two (two-monitor-snapshot :far '(share-h () (tabbed () b))))
         (near (with-cell two "ctxa" "mana" :tree (tree-of '(share-h () a b))))
         (one (snapshot-with
               near
               :monitors (list (first (snapshot-monitors near)))
               :contexts (loop for context in (snapshot-contexts near)
                               collect (context-with
                                        context
                                        :cells (list (first (live-context-cells context)))))))
         (events (events-named :layout-changed (change-events one two))))
    (is (equal '("DP-1" "DP-2") (event-outputs events)))
    (is (equal (mapcar #'container-rule
                       (tree-containers
                        (cell-facts-tree (monitor-cell (event-context two "ctxa") "manb"))))
               (mapcar (lambda (container) (getf container :rule))
                       (event-fact (second events) :containers))))
    (is (every #'event-of-the-table-p events))))

(test a-window-minimised-on-arriving-on-the-other-monitor-gives-no-mark-event
  (let* ((base (two-monitor-snapshot :far '(share-h () b)))
         (sent (with-cell (with-cell base "ctxa" "mana" :tree (tree-of '(share-h ())))
                 "ctxa" "manb" :tree (tree-of '(share-h () b (:minimised a))))))
    (is (equal '(:window-changed :layout-changed :layout-changed)
               (mapcar #'first (change-events base sent))))))

;;; Marks that change with no event of their own, since the window enters or leaves the
;;; layout of one display and stays in that of another

(defun marks-told (events)
  "Those of EVENTS that carry a window, but FOCUS: each as its name, the window's id and the
contexts where it is minimised, fullscreen and maximised."
  (loop for (name . facts) in (remove :focus events :key #'first)
        for window = (getf facts :window)
        when window
          collect (list name (getf window :id) (getf window :minimised)
                        (getf window :fullscreen) (getf window :maximised))))

(defun without-far (snapshot &rest items)
  "SNAPSHOT with ITEMS, and nothing else, tiled in ctxa on the monitor \"manb\"."
  (with-cell snapshot "ctxa" "manb" :tree (tree-of (list* 'share-h () items))))

(test marks-that-go-with-an-unplugged-display-are-told-in-one-event
  "Window a, on both displays in one context, loses the marks it had on the one that went;
those it has on the other as well stay, and nothing is told of them."
  (with-manage-config
    (loop for (near-marks far-marks . told)
            in '((() (:minimised) () () ())
                 (() (:fullscreen) () () ())
                 (() (:maximized) () () ())
                 (() (:minimised :fullscreen) () () ())
                 ((:maximized) (:minimised :fullscreen) () () (:here))
                 ((:minimised) (:minimised))
                 ((:fullscreen) (:fullscreen))
                 ((:maximized) (:maximized))
                 ((:minimised :fullscreen) (:minimised :fullscreen))
                 (() ()))
          do (multiple-value-bind (wm seat near far a) (two-display-wm)
               (declare (ignore seat))
               (setf (slot-value a 'orrery.wm::id) "a"
                     (window-identifier a) "river-a")
               (tile-last far a)
               (loop for (cell . marks) in (list (cons near near-marks) (cons far far-marks))
                     do (dolist (mark marks)
                          (mark-in-cell cell a mark :on)))
               (let ((events (first (published-events wm (lambda () (unplug wm "DP-2")))))
                     (label (format nil "~S here, ~S there" near-marks far-marks)))
                 (is (equal (when told
                              (list (list* :window-changed "a"
                                           (subst (context-id (current-context wm)) :here told))))
                            (marks-told events))
                     "~A: ~S" label (marks-told events))
                 (is (equal `(:outputs ,@(when told '(:window-changed))
                                       :layout-changed :layout-changed)
                            (mapcar #'first events))
                     "~A: ~S" label events)
                 (is (every #'event-of-the-table-p events)))))))

(test a-mark-that-comes-or-goes-with-one-of-two-cells-is-told-as-changed
  "Whatever makes the window enter or leave the layout: its display comes back, or a command
takes it out of that display's layout."
  (let* ((both (with-zoom-mark (two-monitor-snapshot :far '(share-h () a b))
                               "ctxa" 'a :maximized :on "manb"))
         (one (without-far both 'b)))
    (is (equal '((:window-changed "wa" () () ())) (marks-told (change-events both one))))
    (is (equal '((:window-changed "wa" () () ("ctxa"))) (marks-told (change-events one both))))))

(test marks-another-event-of-the-window-tells-give-no-window-changed
  "Window a loses a mark on manb, and another event gives its marks as they are now."
  (let* ((base (two-monitor-snapshot :far '(share-h () a b)))
         (marked (with-zoom-mark base "ctxa" 'a :fullscreen :on "manb"))
         (gone (without-far marked 'b))
         (shaded (without-far (with-minimised marked "ctxa" 'a :on "mana") 'b))
         (elsewhere (with-cell marked "ctxb" "mana" :tree (tree-of '(share-h () a)))))
    (flet ((is-told (expected old new)
             (is (equal expected (marks-told (change-events old new))))))
      (is-told '((:window-minimised "wa" ("ctxa") () ()))
               marked shaded)
      (is-told '((:window-restored "wa" () () ()))
               (with-minimised marked "ctxa" 'a :on "mana") gone)
      (is-told '((:window-zoomed "wa" () () ("ctxa")))
               marked (with-zoom-mark gone "ctxa" 'a :maximized :on "mana"))
      (is-told '((:window-attached "wa" () () ()))
               marked (without-far elsewhere 'b))
      (is-told '((:window-detached "wa" () () ()))
               elsewhere gone)
      (is-told '((:window-changed "wa" () () ()))
               marked (with-event-window gone 'a :app-id "a new app")))))

(test marks-are-told-as-changed-though-the-title-or-another-window-has-an-event
  "WINDOW_CHANGED keeps the order of the windows, whatever each is told for."
  (let* ((marked (with-minimised (two-monitor-snapshot :far '(share-h () a b))
                                 "ctxa" 'a :on "manb"))
         (gone (without-far marked 'b)))
    (is (equal '((:window-title "wa" () () ()) (:window-changed "wa" () () ()))
               (marks-told (change-events marked (with-event-window gone 'a :title "new")))))
    (is (equal '((:window-changed "wa" () () ()) (:window-changed "wb" () () ()))
               (marks-told (change-events marked
                                          (with-event-window gone 'b :app-id "b new app")))))
    (is (equal '((:window-changed "wa" () () ()) (:window-minimised "wb" ("ctxa") () ()))
               (marks-told (change-events marked
                                          (with-minimised gone "ctxa" 'b :on "manb")))))))

(test contexts-that-change-places-change-no-marks
  "The ids of a mark stand in the contexts' order, which has an event of its own."
  (let* ((base (event-snapshot))
         (marked (with-minimised (with-minimised base "ctxa" 'f) "ctxb" 'f))
         (reordered (with-event-context (with-event-context marked "ctxa" :ordinal 0)
                                        "ctxb" :ordinal 1)))
    (is (equal '(:contexts-reordered)
               (mapcar #'first (change-events marked reordered))))))

(test tier-events-follow-the-focused-monitor
  (let* ((base (with-event-context
                (two-monitor-snapshot
                 :monitors (list (list :pad (pad-literal)) '(:id "manb" :held "ctxb")))
                "ctxb" :floats-shown-p nil))
         (moved (snapshot-with base :monitors (reverse (snapshot-monitors base))))
         (events (change-events base moved)))
    (is (equal '((:outputs nil) (:context-switched nil) (:tier-changed :floats)
                 (:tier-changed :pad))
               (mapcar (lambda (event) (list (first event) (event-fact event :tier))) events)))
    (is (every #'event-of-the-table-p events))))

(test the-pad-tier-is-the-focused-monitors-not-the-first-ones
  (let ((snapshot (two-monitor-snapshot
                   :monitors (list (list :connected-p nil :pad (pad-literal))
                                   '(:id "manb")))))
    (is (not (getf (find :pad (event-fact (first (change-events nil snapshot)) :tiers)
                         :key (lambda (tier) (getf tier :tier)))
                   :shown)))))

(test a-float-on-the-second-monitor-of-a-running-wm-is-published
  "A tile floated there gives one layout_changed; moving the float publishes and gives none."
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore seat near a))
      (let ((published '()))
        (add-state-subscriber wm (lambda (old new) (push (list old new) published)))
        (publish-state wm)
        (float-item far b (apply #'rect *float-box*))
        (publish-state wm)
        (is (equal (list :layout-changed)
                   (mapcar #'first (apply #'change-events (first published)))))
        (edit-floating far (lambda (floating)
                             (list (child-with (first floating) :box (rect 0 0 1/2 1/2)))))
        (publish-state wm)
        (is (= 3 (length published)) "the move was not published")
        (is (null (apply #'change-events (first published))))))))

;;; What the feed says of the displays

(defun event-outputs (events)
  "The output each of EVENTS names."
  (mapcar (lambda (event) (event-fact event :output)) events))

(test each-connected-display-has-an-item-by-position
  "In the order of their places whatever was used last, each with the context it shows: the
one it holds, else the shared one."
  (let ((snapshot (two-monitor-snapshot
                   :monitors (list (list :id "manc" :connector "DP-3" :connected-p nil
                                         :held "ctxb" :rect (rect 0 0 10 10))
                                   (list :connector "DP-2" :rect (rect 100 -5 200 50)
                                         :pad (pad-literal :shown nil))
                                   (list :id "mand" :connector "DP-4" :rect (rect 0 100 30 40)
                                         :held "ctxb" :pad (pad-literal :keyboard nil))
                                   (list :id "manb" :connector "DP-1" :description "Near"
                                         :rect (rect 0 0 100 100))))))
    (is (equal (list (output-said :focused nil :pad nil)
                     (output-said :name "DP-4" :description nil :y 100 :width 30 :height 40
                                  :context "ctxb" :held t :focused nil)
                     (output-said :name "DP-2" :description nil :x 100 :y -5
                                  :width 200 :height 50 :pad nil))
               (outputs-fact snapshot)))
    (is (equal (outputs-fact snapshot)
               (event-fact (first (change-events nil snapshot)) :outputs))
        "the snapshot event has them in that order")))

(test a-window-that-goes-to-another-display-is-told-once-whatever-else-changed
  (let* ((base (event-snapshot))
         (sent (with-event-window base 'a :output "DP-2" :app-id "a new app"
                                          :attributes '(("role" . "notes")))))
    (is (equal (list (list :window-changed
                           :window (window-said 'a :output "DP-2" :app-id "a new app"
                                                   :attributes '(("role" . "notes")))))
               (change-events base sent)))))

(test the-windows-that-changed-are-told-in-one-order-for-every-reason
  (let* ((base (with-event-window (event-snapshot) 'c :output "DP-1"))
         (changed (with-event-window
                   (with-event-window (with-event-window base 'a :output "DP-2")
                     'b :app-id "b new app")
                   'c :output "DP-2")))
    (is (equal '((:window-changed "wa") (:window-changed "wb") (:window-changed "wc"))
               (mapcar (lambda (event)
                         (list (first event) (getf (event-fact event :window) :id)))
                       (change-events base changed))))))

(test a-mark-or-a-layout-that-changed-names-the-display-of-its-cell
  "As the newer snapshot has it, connected or not."
  (let* ((monitors '((:connector "DP-1") (:id "manb" :connector "DP-2" :connected-p nil)))
         (base (two-monitor-snapshot :far '(share-h () a) :monitors monitors))
         (both (lambda (edit)
                 (funcall edit (funcall edit base "mana") "manb"))))
    (flet ((is-told (names old new)
             (let ((events (change-events old new)))
               (is (equal names (mapcar #'first events)))
               (is (equal '("DP-1" "DP-2") (event-outputs events)) "~S" names))))
      (let ((minimised (funcall both (lambda (snapshot monitor)
                                       (with-minimised snapshot "ctxa" 'a :on monitor)))))
        (is-told '(:window-minimised :window-minimised) base minimised)
        (is-told '(:window-restored :window-restored) minimised base)
        (let ((events (change-events base (with-monitor minimised "manb" :connector "DP-9"))))
          (is (equal '("DP-1" "DP-9") (event-outputs events)) "the older connector")))
      (let ((events (change-events
                     base (with-monitor (funcall both (lambda (snapshot monitor)
                                                        (with-cell snapshot "ctxa" monitor
                                                          :tree (tree-of '(share-v () a)))))
                                        "manb" :connector "DP-9"))))
        (is (equal '("DP-1" "DP-9") (event-outputs (events-named :layout-changed events)))
            "a display taken over, its layout changed at once"))
      (is-told '(:window-zoomed :window-zoomed)
               base (funcall both (lambda (snapshot monitor)
                                    (with-zoom-mark snapshot "ctxa" 'a :maximized :on monitor))))
      (is-told '(:layout-changed :layout-changed)
               base (funcall both (lambda (snapshot monitor)
                                    (with-cell snapshot "ctxa" monitor
                                      :tree (tree-of '(share-v () a)))))))))

(defun published-events (wm change)
  "The events of each snapshot WM publishes for CHANGE, a function that changes it."
  (let ((published '()))
    (add-state-subscriber wm (lambda (old new)
                               (when old (push (change-events old new) published))))
    (publish-state wm)
    (let ((*wm* wm))
      (funcall change))
    (publish-state wm)
    (nreverse published)))

(test each-way-a-display-changes-is-published-as-the-outputs-the-query-then-serves
  (with-manage-config
    (flet ((wm () (app-pad-wm :contexts '((:name "web"))))
           (one-display () (make-test-wm :outputs '(("DP-1" (0 0 100 100))))))
      (loop
        for (what wm change)
          in (list
              (list "a hold begins" (wm) (lambda () (hold *wm* "web" "DP-2")))
              (let ((wm (wm)))
                (hold wm "web" "DP-2")
                (list "a jump ends a hold" wm
                      (lambda () (release-hold *wm* (monitor-on *wm* "DP-2")))))
              (list "the context is switched" (wm)
                    (lambda () (switch-to-context *wm* (find-context *wm* "web"))))
              (list "the focus goes to another display" (wm)
                    (lambda () (focus-monitor (wm-seat *wm*) (monitor-on *wm* "DP-2") *wm*)))
              (let ((wm (wm)))
                (show-on wm (find-context wm "app") "DP-2")
                (list "a pad travels" wm
                      (lambda () (show-on *wm* (find-context *wm* "app") "DP-1"))))
              (list "a display moves" (wm)
                    (lambda () (setf (output-y (monitor-output (monitor-on *wm* "DP-2"))) 30)))
              (list "a display changes size" (wm)
                    (lambda ()
                      (setf (output-width (monitor-output (monitor-on *wm* "DP-2"))) 30)))
              (list "the focused display goes" (wm) (lambda () (unplug *wm* "DP-1")))
              (list "a display comes" (wm) (lambda () (plug *wm* "DP-3")))
              (list "another display takes a monitor over" (one-display)
                    (lambda ()
                      (unplug *wm* "DP-1")
                      (plug *wm* "HDMI-1" :description "Other")))
              (list "another display is on the connector" (one-display)
                    (lambda ()
                      (unplug *wm* "DP-1")
                      (plug *wm* "DP-1" :description "Other"))))
        for published = (published-events wm change)
        do (is (= 1 (length published)) "~A: published ~D times" what (length published))
           (let ((told (events-named :outputs (first published))))
             (is (= 1 (length told)) "~A: ~S" what told)
             (is (equalp (gethash "outputs"
                                  (decoded-line (event-line (first told) 0 (constantly 0))))
                         (coerce (served-items wm "outputs") 'vector))
                 "~A: the event is not what the query serves" what))))))

(test a-window-sent-to-another-display-in-its-context-is-changed-and-no-more
  "It stays attached; each of the two cells says its layout changed, and the container
that holds the focus is the other display's."
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (declare (ignore far))
      (setf (window-identifier a) "river-a")
      (focus-in-order seat near (list a) wm)
      (let ((events (first (published-events
                            wm (lambda () (run-command wm #'move-to-output "DP-2"))))))
        (is (equal '(:window-changed :layout-changed :layout-changed :focused-container)
                   (remove :focus (mapcar #'first events))))
        (is (equal "DP-2" (getf (event-fact (first events) :window) :output)))
        (is (equal '("DP-1" "DP-2")
                   (sort (event-outputs (events-named :layout-changed events)) #'string<)))))))

(test a-window-that-only-comes-into-sight-or-goes-gives-no-window-changed
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore seat near far))
      (setf (window-identifier a) "river-a")
      (flet ((told ()
               (let ((other (if (eq (current-context wm) (find-context wm "web"))
                                (first (remove (find-context wm "web") (context-sequence wm)))
                                (find-context wm "web"))))
                 (mapcar #'first (first (published-events
                                         wm (lambda () (switch-to-context wm other))))))))
        (is (not (member :window-changed (told))))
        (is (not (member :window-changed (told))))))))
