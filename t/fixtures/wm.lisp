;;;; Hand-built WMs, seats and outputs; no compositor.

(in-package #:orrery/tests)

(defun fresh-layer-seat ()
  "A river-layer-shell-seat-v1 object that is connected to nothing."
  (make-instance 'layer-shell:river-layer-shell-seat-v1))

(defun sized-output (width height &key (x 0) (y 0) connector monitor)
  "An output with no proxy that river has sized WIDTH by HEIGHT at (X Y). With CONNECTOR
it has that display's identity; with MONITOR it is the output MONITOR is connected by."
  (let ((output (make-output nil)))
    (setf (output-x output) x
          (output-y output) y
          (output-width output) width
          (output-height output) height)
    (when connector
      (setf (output-identity output) (display-identity connector "")))
    (when monitor
      (setf (monitor-output monitor) output))
    output))

(defun proxied-output (&rest arguments)
  "A SIZED-OUTPUT of ARGUMENTS with a river-output-v1 object that is connected to nothing."
  (let ((output (apply #'sized-output arguments)))
    (setf (output-proxy output) (make-instance 'rwm:river-output-v1))
    output))

(defclass versioned-proxy ()
  ((version :initarg :version
            :reader com.andrewsoutar.cl-wayland-client/core:version))
  (:documentation "A global proxy stand-in that answers VERSION, for the steps
that ask what the compositor's protocol offers before sending a request."))

(defun river-manager (&optional (version 6))
  "A window manager global stand-in river bound at VERSION, by default the one the
protocol in this tree declares, high enough for every versioned request the WM
sends. A test of a gate passes the version the gate turns on."
  (make-instance 'versioned-proxy :version version))

(defun sized-window (proxy node width height &optional id)
  "A window whose proxy is PROXY, node NODE and id ID, sized WIDTH by HEIGHT."
  (let ((window (make-window proxy node id)))
    (setf (window-width window) width
          (window-height window) height)
    window))

(defun adopted-window (proxy node &optional (width 0) (height 0) id)
  "A window river announced and orrery has adopted, WIDTH by HEIGHT, with the id ID."
  (let ((window (sized-window proxy node width height id)))
    (setf (orrery.wm::window-new-p window) nil)
    window))

(defun register-windows (wm &rest windows)
  "Make WINDOWS the windows river has announced to WM, in that order; return WM."
  (setf (wm-windows wm) windows)
  wm)

;;; Focus order is part of a seat's history, so the fixtures below go through
;;; FOCUS-IN-ORDER or build occurrences.

(defparameter *bare-cell* :bare-cell
  "The cell a test passes to a seat that has no WM: a seat does not read it.")

(defun focus-in-order (seat cell windows &optional (wm *wm*))
  "Focus each of WINDOWS on SEAT in CELL in turn, the first of them first, so
that the last ends as the most recent; return SEAT. With WM, the primary seat's focus
moves the focused monitor to CELL's."
  (dolist (window windows seat)
    (setf (seat-focus seat cell wm) window)))

(defun window-occurrences (windows &optional (cell *bare-cell*))
  "One occurrence of each of WINDOWS in CELL, most recent first."
  (mapcar (lambda (window) (occurrence cell window)) windows))

(defun switch-over (windows &optional (cell *bare-cell*))
  "A pending switch over the occurrences of WINDOWS in CELL, most recent first:
what SWITCH-WINDOW starts."
  (start-switch (window-occurrences windows cell)))

(defun switch-offered-occurrences (seat)
  "The occurrences SEAT's pending switch offers, in order, or NIL without one."
  (let ((switch (seat-switch seat)))
    (and switch (orrery.model::pending-switch-snapshot switch))))

(defun switch-offerings (seat)
  "The windows SEAT's pending switch offers, in order, or NIL without one."
  (mapcar #'occurrence-window (switch-offered-occurrences seat)))

(defparameter *float-box* '(1/4 1/4 1/2 1/2)
  "The box tests float their windows in, as the fixtures take it: (x y width
height), fractions of the padded area.")

(defun floats-in-box (&rest entries)
  "The floats for MAKE-TEST-WM's :FLOATING or CELL-WITH-FLOATS: each of ENTRIES,
a window or a list (WINDOW . MARKS), floating in *FLOAT-BOX*."
  (mapcar (lambda (entry)
            (destructuring-bind (window &rest marks) (if (consp entry) entry (list entry))
              (list window *float-box* marks)))
          entries))

(defun boxed-window (name &optional (box (apply #'rect *float-box*)))
  "An adopted window whose proxy is NAME, a keyword, which remembers BOX, a rect of
fractions, from its last float."
  (let ((window (adopted-window name (intern (format nil "~A-NODE" name) :keyword))))
    (orrery.wm::remember-box window box)
    window))

(defun add-floats (cell floating)
  "Float into CELL, in order, each of FLOATING, a list of (WINDOW BOX [MARKS]):
WINDOW a window struct, BOX a list (x y width height) of fractions, and MARKS its
marks as a floating entry. The cell must not hold the windows. Return CELL."
  (dolist (child (boxed-floating-list floating))
    (add-floating cell child))
  cell)

(defun cell-with-floats (tree floating)
  "A cell whose tree is the literal TREE and whose floating list holds FLOATING,
as for ADD-FLOATS."
  (add-floats (make-cell :tree (tree-of tree) :minter (counting-minter)) floating))

(defmacro with-manage-rules (&body body)
  "Run BODY with the globals a manage sequence reads, but not the style, bound to
the tests' own values: the default rule a new cell's root takes, the rules it
cycles through and the new-window policy (STD-001)."
  `(let ((*default-rule* 'share-h)
         (*rules* '(share-h share-v))
         (*new-window-policy* :after-focused))
     ,@body))

(defmacro with-manage-config (&body body)
  "Run BODY with the globals a manage sequence, or an edit it follows, reads bound
to the tests' own values: WITH-MANAGE-RULES' and the style a plan is evaluated in."
  `(with-manage-rules
     (let ((*style* (make-style)))
       ,@body)))

(defun make-test-wm (&key tree plan (seats (list (make-seat :seat))) focus area
                       (manager (river-manager)) (xkb-bindings :xkb-bindings)
                       outputs axis-bindings activation-manager layer-shell
                       workspace-manager contexts minter floating global-binder
                       subscribers pending-restore held-p on-restore-failed on-ready
                       idle-notifier river-session)
  "A WM built by hand. TREE is its first context's tree, a tree or a tree literal
\(a new cell's tree without one), and PLAN the cell's stored plan, a plan or a plan
literal (a new cell's empty plan without one); SEATS its seats, by default one; FOCUS the
windows the first seat focuses in that cell, in focus order, the most recent last;
AREA (x y width height) the one connected display, of no connector. OUTPUTS, a list of
\(CONNECTOR (x y width height)), is the connected displays instead: the WM's monitor, which
keeps the focus, becomes the first, and a new monitor each other. FLOATING, a list of
\(WINDOW BOX [MARKS]) as for ADD-FLOATS, is what the current context's cell floats, seeded
after the further contexts and the sequence rules, so FOCUS may name those
windows. CONTEXTS describes the further
contexts, most recently used first after the first: a list of plists, one per
context, whose keys are all optional, :TREE, :PLAN and :FOCUS as above for that
context's cell, :FLOATING as above for the cell's floats, and :NAME its name. The sequence rules apply, so a further context
that is blank, unnamed and not last is collected, and a trailing blank one is
added. MANAGER is the window manager global, by default a stand-in bound at an
up-to-date version (RIVER-MANAGER); XKB-BINDINGS a keyword stand-in the request
recorders ignore; AXIS-BINDINGS the river_axis_bindings_v1 proxy,
ACTIVATION-MANAGER the river_activation_manager_v1 proxy, LAYER-SHELL the
river_layer_shell_v1 proxy and WORKSPACE-MANAGER the river_workspace_manager_v1
proxy, and IDLE-NOTIFIER the ext_idle_notifier_v1 proxy, each by default NIL: not
bound. SUBSCRIBERS, PENDING-RESTORE, HELD-P and ON-RESTORE-FAILED are the WM's
initargs of those names (state subscribers, the restore it waits for, whether the hold is on, and what its failure calls), by
default none. The WM and its cells share
one new minter, or MINTER when given: an ALPHABET-MINTER with OUTPUTS, whose ids a restart
file can hold, else a counting one. A cell stores its tree stamped, a copy whenever the tree
has a container without an id: read the tree back with CELL-TREE, and evaluate a
plan from that, never from the literal."
  (let ((minter (or minter (if outputs (alphabet-minter) (counting-minter)))))
    (labels ((new-cell (tree plan)
               (apply #'make-cell
                      :minter minter
                      (append (when tree
                                (list :tree (if (container-p tree) tree (tree-of tree))))
                              (when plan
                                (list :plan (if (plan-p plan) plan (plan-from-literal plan)))))))
             (add-further-context (wm spec)
               (destructuring-bind (&key tree plan focus name floating) spec
                 (let* ((cell (add-floats (new-cell tree plan) floating))
                        (context (add-context wm cell)))
                   (focus-in-order (first (wm-seats wm)) cell focus)
                   (when name
                     (name-context wm context name))))))
      (let ((wm (make-instance
                 'wm :minter minter :manager manager :xkb-bindings xkb-bindings
                     :axis-bindings axis-bindings
                     :activation-manager activation-manager
                     :layer-shell layer-shell :workspace-manager workspace-manager
                     :global-binder global-binder :idle-notifier idle-notifier
                     :cell (new-cell tree plan)
                     :subscribers subscribers :pending-restore pending-restore
                     :river-session river-session
                     :held-p held-p :on-restore-failed on-restore-failed
                     :on-ready on-ready :project-host (make-project-host))))
        (setf (wm-seats wm) seats)
        (focus-in-order (first seats) (presented-cell wm) focus)
        (dolist (spec contexts)
          (add-further-context wm spec))
        (when contexts
          (tidy-contexts wm))
        (add-floats (presented-cell wm) floating)
        (loop for (connector rect) in (if area (list (list nil area)) outputs)
              for monitor = (focused-monitor wm) then (add-monitor wm)
              do (set-up-monitor wm connector :area rect :monitor monitor))
        wm))))

(defun contexts-wm (home-windows &rest other-contexts)
  "A WM whose current context holds HOME-WINDOWS and whose further contexts,
most recently used after it, are OTHER-CONTEXTS, each a plist of :WINDOWS and
:NAME. Each context's tree is a SHARE-H of its windows, focused on the first of
them; every window is registered once. Each window is an adopted one."
  (labels ((cell-spec (windows)
             (when windows
               (list :tree (list* 'share-h nil windows)
                     :focus (reverse windows))))
           (context-spec (spec)
             (destructuring-bind (&key windows name) spec
               (append (cell-spec windows) (when name (list :name name))))))
    (let* ((groups (cons home-windows
                         (mapcar (lambda (spec) (getf spec :windows)) other-contexts)))
           (wm (apply #'make-test-wm
                      :contexts (mapcar #'context-spec other-contexts)
                      (cell-spec home-windows))))
      (apply #'register-windows wm (remove-duplicates (apply #'append groups)
                                                     :from-end t)))))

;;; A WM's monitors, and a context's cell for one. Tests reach a cell through CELL-OF,
;;; so that a change to what a context holds is made here.

(defun set-up-monitor (wm connector &key area (monitor (add-monitor wm)))
  "Say that MONITOR of WM, by default a new one, is the display on CONNECTOR; with AREA,
\(x y width height), it is connected, by an output river has sized there, whose proxy is a
river_output_v1 object connected to nothing. Return MONITOR."
  (setf (monitor-connector monitor) connector)
  (when area
    (destructuring-bind (x y width height) area
      (alexandria:appendf (wm-outputs wm)
                          (list (proxied-output width height :x x :y y
                                                :connector connector :monitor monitor)))))
  monitor)

(defparameter *two-outputs* '(("DP-1" (0 0 100 100)) ("DP-2" (100 0 200 100)))
  "Two displays side by side, as MAKE-TEST-WM's :OUTPUTS takes them: DP-1, 100 by 100,
and DP-2, 200 by 100.")

(defun two-monitor-wm (&rest arguments)
  "A WM as MAKE-TEST-WM builds it from ARGUMENTS, on two connected displays side by side:
DP-1, 100 by 100, which its one monitor becomes and which has the focus, and DP-2, 200 by
100, whose cells are blank."
  (apply #'make-test-wm :outputs *two-outputs* arguments))

(defun tile-last (cell &rest items)
  "Put ITEMS, windows or embeds, last in the root of CELL's tree, in order."
  (dolist (item items)
    (edit-tree cell (lambda (tree) (tree-insert tree item :last)))))

(defun two-display-wm (&rest arguments)
  "A TWO-MONITOR-WM built from ARGUMENTS whose current context tiles :A on DP-1 and :B on
DP-2: (values WM SEAT NEAR FAR A B), SEAT its first seat and NEAR and FAR the two cells."
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (register-windows
                (apply #'two-monitor-wm :tree (list 'share-h nil a) arguments)
                a b))
           (near (cell-of wm (current-context wm) "DP-1"))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far b)
      (values wm (first (wm-seats wm)) near far a b))))

(defun known-monitor (wm connector)
  "The monitor of WM that is, or was last, on CONNECTOR, or NIL."
  (find connector (wm-monitors wm) :key #'monitor-connector :test #'equal))

(defun monitor-on (wm connector)
  "The KNOWN-MONITOR of WM on CONNECTOR; an error when there is none."
  (or (known-monitor wm connector)
      (error "No monitor of the WM is on ~A." connector)))

(defun named-monitor (wm connector)
  "MONITOR-ON CONNECTOR, or without one the focused monitor of WM."
  (if connector (monitor-on wm connector) (focused-monitor wm)))

;;; Displays that come and go. UNPLUG and PLUG do to a WM what river's events do, then
;;; settle it (SETTLE-MONITORS) and check what that left (SETTLED-FAULT). Every test of a
;;; display that comes or goes uses them.

(defclass announced-output (rwm:river-output-v1)
  ((connector :initarg :connector :reader announced-connector)
   (description :initarg :description :reader announced-description))
  (:documentation "The proxy of an output ANNOUNCE made, with what IDENTIFY will say of it."))

(defvar *last-rects* (make-hash-table :test 'eq :weakness :key)
  "The rect, (x y width height), of each monitor UNPLUG took the output of.")

(defun output-of-display (wm connector)
  "The output of WM's display on CONNECTOR, identified or only announced, or NIL."
  (find connector (wm-outputs wm)
        :key (lambda (output)
               (let ((identity (output-identity output)))
                 (if identity
                     (display-identity-connector identity)
                     (announced-connector (output-proxy output)))))
        :test #'equal))

(defun announce (wm connector &key rect description)
  "Announce to WM the display on CONNECTOR, as river does before orrery can tell which it
is: an output river has sized, without an identity. Return it. RECT, (x y width height), and
DESCRIPTION, a string IDENTIFY will give it, are by default what the monitor last there had;
a display WM has not met is 100 by 100, right of the others, without a description."
  (let ((monitor (known-monitor wm connector)))
    (destructuring-bind (x y width height)
        (or rect
            (gethash monitor *last-rects*)
            (list (loop for output in (wm-outputs wm)
                        maximize (+ (output-x output) (output-width output)))
                  0 100 100))
      (let ((output (sized-output width height :x x :y y)))
        (setf (output-proxy output)
              (make-instance 'announced-output
                             :connector connector
                             :description (or description
                                              (and monitor (monitor-description monitor))
                                              "")))
        (alexandria:appendf (wm-outputs wm) (list output))
        output))))

(defun fault-once-settled (wm &optional (change (constantly nil)))
  "Call CHANGE, which does to WM what an event of river does, settle WM's displays, and
answer what is wrong then (SETTLED-FAULT), or NIL."
  (let ((*wm* wm)
        (held (held-leaves-of wm)))
    (funcall change)
    (settled-fault wm :held held :settled-p (settle-monitors wm))))

(defun settle-displays (wm &optional (change (constantly nil)))
  "Check that nothing is wrong once CHANGE was called and WM settled (FAULT-ONCE-SETTLED)."
  (let ((fault (fault-once-settled wm change)))
    (is (null fault) "once settled, ~A" fault)))

(defun identify-outputs (wm connectors)
  "Say which displays those ANNOUNCEd to WM on CONNECTORS are, without settling."
  (dolist (connector connectors)
    (let ((output (output-of-display wm connector)))
      (setf (output-identity output)
            (display-identity connector (announced-description (output-proxy output)))))))

(defun identify (wm &rest connectors)
  "Say which displays those ANNOUNCEd to WM on CONNECTORS are, all at once, and settle."
  (settle-displays wm (lambda () (identify-outputs wm connectors))))

(defun plug (wm connector &rest keys &key rect description)
  "Connect the display on CONNECTOR to WM: ANNOUNCE it with KEYS, then IDENTIFY it."
  (declare (ignore rect description))
  (apply #'announce wm connector keys)
  (identify wm connector))

(defun remove-outputs (wm connectors)
  "Remove the displays on CONNECTORS from WM as river's removal does (FORGET-OUTPUT),
without settling."
  (dolist (connector connectors)
    (let* ((output (output-of-display wm connector))
           (monitor (find output (wm-monitors wm) :key #'monitor-output)))
      (when monitor
        (setf (gethash monitor *last-rects*)
              (list (output-x output) (output-y output)
                    (output-width output) (output-height output))))
      (forget-output wm output))))

(defun unplug (wm &rest connectors)
  "Remove the displays on CONNECTORS from WM, all at once (REMOVE-OUTPUTS), and settle."
  (settle-displays wm (lambda () (remove-outputs wm connectors))))

;;; What holds of a WM whose displays have settled

(defun leaves-of (cell)
  "The windows and embeds CELL holds, those of its tiles and then of its floats."
  (contents-leaves (contents (cell-tree cell) (cell-floating cell))))

(defun held-leaves-of (wm)
  "The windows and embeds the cells of WM hold, each once."
  (remove-duplicates (loop for cell in (wm-cells wm) append (leaves-of cell))
                     :test #'same-leaf-p))

(defun hosted-leaves (wm)
  "The leaves in the cells of each monitor of WM that has a host: there should be none."
  (loop for monitor in (wm-monitors wm)
        when (monitor-host monitor)
          append (loop for context in (all-contexts wm)
                       append (leaves-of (context-cell context monitor)))))

(defun container-ids-of (cell)
  "The ids of the containers CELL holds, in its tree and its floats."
  (loop for item in (cons (cell-tree cell) (mapcar #'child-item (cell-floating cell)))
        when (container-p item)
          append (mapcar #'container-id (orrery.model::tree-containers item))))

(defun repeated-p (items &optional (test #'equal))
  "True when two of ITEMS are the same by TEST."
  (loop for (item . others) on items thereis (member item others :test test)))

(defun hosts-go-round-p (wm)
  "True when following a host of WM does not end."
  (some (lambda (monitor)
          (loop repeat (1+ (length (wm-monitors wm)))
                for host = monitor then (monitor-host host)
                always host))
        (wm-monitors wm)))

(defun same-image-p (one other)
  "True when ONE and OTHER, images of one WM (WM-IMAGE), have the same objects, and each
the same facts by EQL."
  (and (= (length one) (length other))
       (every (lambda (a b) (and (eq (car a) (car b)) (every #'eql (cdr a) (cdr b))))
              one other)))

(defun displacement-restarted (wm record)
  "RECORD, a displacement of WM, as a restart leaves it: without the windows that closed
since."
  (let ((tree (displacement-tree record))
        (floating (displacement-floating record)))
    (multiple-value-bind (tree floating)
        (without-windows tree floating
                         (set-difference (remove-if #'embed-p
                                                    (contents-leaves (contents tree floating)))
                                         (wm-windows wm)))
      (displacement tree (remove nil (mapcar #'settled-entry floating))))))

(defun stale-occurrence-p (wm occurrence)
  "True when OCCURRENCE is of a window an embed has stopped showing: one its cell neither
holds nor shows, where the context has an embed."
  (let ((cell (occurrence-cell occurrence))
        (window (occurrence-window occurrence)))
    (and (not (cell-holds-window-p cell window))
         (context-embeds (cell-context wm cell))
         (loop for embed in (tree-embeds (cell-tree cell))
               for home = (orrery.wm::embed-home wm cell embed)
               never (and home (member window (tree-windows (cell-tree home))))))))

(defun text-restarted (wm)
  "The restart file WM's state makes, without the two things a restart leaves out of it: see
DISPLACEMENT-RESTARTED, and STALE-OCCURRENCE-P for the primary seat's history."
  (let* ((seat (first (wm-seats wm)))
         (history (and seat (seat-stored-history seat)))
         (displaced (loop for cell in (wm-cells wm)
                          for displacement = (cell-displacement cell)
                          when displacement collect (cons cell displacement))))
    (flet ((write-state (history record-of)
             (when seat
               (setf (orrery.wm::seat-%focus-history seat) history))
             (loop for (cell . record) in displaced
                   do (setf (cell-displacement cell) (funcall record-of record)))))
      (unwind-protect
           (progn
             (write-state (remove-if (lambda (occurrence) (stale-occurrence-p wm occurrence))
                                     history)
                          (lambda (record) (displacement-restarted wm record)))
             (saved-text wm))
        (write-state history #'identity)))))

(defun saved-fault (wm)
  "What is wrong with the restart file WM's state makes, a string, or NIL: it is refused, or a
WM restored from it makes another (TEXT-RESTARTED). For the while each window has an id and
an identifier a file can hold, and each context has its cells in the order of the monitors,
as a restored one does: that order says nothing."
  (let ((windows (loop with mint = (alphabet-minter)
                       for window in (wm-windows wm)
                       for name = (format nil "77777~A" (funcall mint))
                       collect (list window (window-id window) (window-identifier window)
                                     name)))
        (cells (loop for context in (all-contexts wm)
                     collect (cons context (orrery.wm::context-cells context)))))
    (flet ((name-window (window id identifier)
             (setf (slot-value window 'orrery.wm::id) id
                   (window-identifier window) identifier)))
      (loop for (window nil nil name) in windows
            do (name-window window name name))
      (loop for (context . its-own) in cells
            do (setf (orrery.wm::context-cells context)
                     (loop for monitor in (wm-monitors wm)
                           collect (assoc monitor its-own))))
      (unwind-protect
           (let ((text (saved-text wm)))
             (multiple-value-bind (saved problem) (decode-restart-text text)
               (if problem
                   (format nil "its file is refused: ~A" problem)
                   (let* ((again (saved-text (restored-as-saved saved)))
                          (text (if (equal again text) text (text-restarted wm)))
                          (place (mismatch text again)))
                     (when place
                       (flet ((near (text)
                                (subseq text (max 0 (- place 60))
                                        (min (length text) (+ place 60)))))
                         (format nil "its file makes another after a restart: ~A~%not ~A"
                                 (near again) (near text))))))))
        (loop for (window id identifier) in windows
              do (name-window window id identifier))
        (loop for (context . its-own) in cells
              do (setf (orrery.wm::context-cells context) its-own))))))

(defun settled-fault (wm &key held (settled-p t))
  "The first thing that is wrong with WM, a string, once SETTLE-MONITORS has answered
SETTLED-P, or NIL. HELD are the leaves its cells held before. *WM* is WM."
  (let* ((cells (wm-cells wm))
         (monitors (wm-monitors wm))
         (connected (remove-if-not #'monitor-output monitors))
         (stored (seat-stored-cell (first (wm-seats wm))))
         (lost (set-difference held (held-leaves-of wm) :test #'same-leaf-p)))
    (flet ((each-has-a-cell-p (context)
             (let ((its-own (mapcar #'car (orrery.wm::context-cells context))))
               (and (= (length its-own) (length monitors))
                    (null (set-difference monitors its-own)))))
           (recorded-unhosted-p (monitor)
             (and (not (monitor-host monitor))
                  (some (lambda (context) (cell-displacement (context-cell context monitor)))
                        (all-contexts wm))))
           (owes-without-record-p (context)
             (loop for (monitor . cell) in (orrery.wm::context-cells context)
                   thereis (loop for guest in (cell-guests cell)
                                 thereis (loop for id in (guest-owed-to guest)
                                               for owed = (monitor-by-id wm id)
                                               thereis (not (or (eq owed monitor)
                                                                (and owed
                                                                     (cell-displacement
                                                                      (context-cell
                                                                       context owed)))))))))
           (awaited-p ()
             (set-difference (wm-outputs wm) (mapcar #'monitor-output connected))))
      (cond ((not settled-p) "the settling failed")
            (lost (if (embed-p (first lost)) "an embed is in no cell" "a window is in no cell"))
            ((some (lambda (cell) (repeated-p (leaves-of cell) #'same-leaf-p)) cells)
             "a cell holds a leaf twice")
            ((repeated-p (loop for cell in cells append (container-ids-of cell)))
             "two containers have one id")
            ((notevery #'each-has-a-cell-p (all-contexts wm))
             "a context has not one cell for each monitor")
            ((hosts-go-round-p wm) "the hosts go round")
            ((hosted-leaves wm) "a monitor with a host holds a leaf")
            ((some #'recorded-unhosted-p monitors) "a monitor without a host has a displacement")
            ((some #'owes-without-record-p (all-contexts wm))
             "a guest is owed to a monitor without a displacement")
            ((and stored connected (not (awaited-p))
                  (not (eq (orrery.wm::cell-monitor wm stored) (focused-monitor wm))))
             "the primary seat's cell is not on the focused monitor")
            ((let ((before (orrery.wm::wm-image wm)))
               (settle-monitors wm)
               (not (same-image-p before (orrery.wm::wm-image wm))))
             "a second settling changes something")
            (t (saved-fault wm))))))

(defun leave-hosted (wm connector host)
  "Say by hand that the display on CONNECTOR of WM is not connected, and that the monitor on
HOST, or none when NIL, has its windows. Nothing is moved."
  (let ((monitor (monitor-on wm connector)))
    (setf (monitor-output monitor) nil
          (monitor-host monitor) (and host (monitor-on wm host)))))

(defun add-bare-output (wm &key (x 1000) (width 1000) (height 600))
  "Connect to WM an output that no monitor has yet, WIDTH by HEIGHT at X, and answer it."
  (let ((output (proxied-output width height :x x)))
    (alexandria:appendf (wm-outputs wm) (list output))
    output))

(defun use-other-display (wm)
  "Reverse the order of use of WM's displays, and change nothing else."
  (setf (wm-monitors wm) (reverse (wm-monitors wm))))

(defun cell-of (wm &optional (context (current-context wm)) connector)
  "The cell of CONTEXT, by default WM's current one: a context, even one WM no
longer has, or a designator of one of WM's (FIND-CONTEXT). It is the one for the
monitor on CONNECTOR (MONITOR-ON), or without CONNECTOR for the focused monitor."
  (context-cell (if (typep context 'context) context (find-context wm context))
                (named-monitor wm connector)))

(defun current-pad-of (wm &optional connector)
  "The current pad of the monitor of WM on CONNECTOR, or without one of the focused one."
  (monitor-current-pad (named-monitor wm connector)))

(defun pad-shown-flag-of (wm &optional connector)
  "Whether that monitor (CURRENT-PAD-OF) is marked as showing its current pad."
  (monitor-pad-shown-p (named-monitor wm connector)))

(defun summoner-of (wm &optional connector)
  "The summoner that monitor (CURRENT-PAD-OF) records, or NIL."
  (monitor-pad-summoner (named-monitor wm connector)))

(defun hold (wm context &rest connectors)
  "Make the monitors of WM on CONNECTORS hold CONTEXT, a designator, or nothing when NIL."
  (dolist (connector connectors)
    (setf (monitor-held-context (monitor-on wm connector))
          (and context (find-context wm context)))))

(defun holds-on (wm context window)
  "The connectors of the displays on which the cell of CONTEXT, a context or a designator
of one of WM's, holds WINDOW."
  (loop for monitor in (wm-monitors wm)
        for connector = (monitor-connector monitor)
        when (cell-holds-window-p (cell-of wm context connector) window)
          collect connector into connectors
        finally (return (sort connectors #'string<))))

(defun last-used-on (wm context connector)
  "Say that CONTEXT, a designator of one of WM's, was last used on CONNECTOR, or with NIL on
no display."
  (setf (orrery.wm::context-last-monitor (find-context wm context))
        (and connector (monitor-on wm connector))))

(defun keyboard-on (wm seat)
  "Where SEAT's keyboard is: (WINDOW CONNECTOR)."
  (multiple-value-bind (window cell) (keyboard-focus seat wm)
    (list window (and cell (monitor-connector (cell-monitor wm cell))))))

(defun embed-of (wm context &optional connector)
  "An embed of the cell CELL-OF answers for WM, CONTEXT and CONNECTOR."
  (embed (context-id (if (typep context 'context) context (find-context wm context)))
         (monitor-id (named-monitor wm connector))))

;;; Helpers of embeds, pads and zooms that the tests of displays coming and going share

(defun app-pad-wm (&rest arguments &key (outputs *two-outputs*) window &allow-other-keys)
  "A WM over OUTPUTS, built from any other ARGUMENTS as MAKE-PAD-WM takes them, whose
current context tiles a, focused, on DP-1, and whose pad \"app\" is empty, or with WINDOW
floats it in its cell on DP-2: (values WM SEAT PAD A)."
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (apply #'make-pad-wm :pad "app" :pads '() :pinned '() :outputs outputs
                      :tree (list 'share-h nil a) :focus (list a)
                      (alexandria:remove-from-plist arguments :outputs :window)))
           (pad (find-context wm "app")))
      (when window
        (add-floats (cell-of wm pad "DP-2") (floats-in-box window))
        (register-windows wm a window))
      (values wm (first (wm-seats wm)) pad a))))

(defun show-on (wm pad connector)
  "Make PAD the shown pad of the display on CONNECTOR, asking for no focus."
  (summon-pad pad nil wm nil (monitor-on wm connector)))

(defun pad-connector (wm pad window)
  "The connector of the display whose cell of PAD holds WINDOW, or NIL."
  (loop for monitor in (wm-monitors wm)
        when (cell-holds-window-p (context-cell pad monitor) window)
          return (monitor-connector monitor)))

(defun three-display-embed-wm (&rest homes)
  "A WM on DP-1, focused, DP-2 and DP-3 whose context \"web\" tiles :W1 and :W4 on DP-1, :W2
on DP-2 and :W3 on DP-3, and whose current context embeds on DP-1 the cell of \"web\" for
each of HOMES: (values WM HOST EMBEDS WINDOWS), HOST the embedding cell and WINDOWS those
four in the order of their names."
  (destructuring-bind (w1 w2 w3 w4) (adopted-windows :w1 :w2 :w3 :w4)
    (let* ((wm (register-windows
                (make-test-wm :outputs (append *two-outputs* '(("DP-3" (300 0 100 100))))
                              :contexts '((:name "web")))
                w1 w2 w3 w4))
           (host (cell-of wm (current-context wm) "DP-1"))
           (embeds (loop for home in homes collect (embed-of wm "web" home))))
      (tile-last (cell-of wm "web" "DP-1") w1 w4)
      (tile-last (cell-of wm "web" "DP-2") w2)
      (tile-last (cell-of wm "web" "DP-3") w3)
      (apply #'tile-last host embeds)
      (values wm host embeds (list w1 w2 w3 w4)))))

(defun embedded-windows (wm cell)
  "The windows each embed of CELL shows there, a list for each, in the tree's order."
  (loop for (nil . shown) in (cell-shown-embeds wm cell)
        collect (and shown (tree-windows shown))))

(defun fullscreen-start (window output)
  "The calls that tell WINDOW's client it is fullscreen on OUTPUT."
  (let ((proxy (window-proxy window)))
    `((:inform-fullscreen ,proxy) (:fullscreen ,proxy ,output))))

(defun output-on (wm connector)
  "The output WM's monitor on CONNECTOR is connected by."
  (monitor-output (monitor-on wm connector)))

(defun calls-about (window calls)
  "The CALLS that name WINDOW."
  (remove-if-not (lambda (call) (eq (window-proxy window) (second call))) calls))

;;; The pinned context (SL-029): every WM has one, outside the sequence, so a
;;; test that needs something in it builds its WM with MAKE-PINNED-WM.

(defun pinned-cell (wm)
  "The cell of WM's pinned context: the one context outside the sequence."
  (cell-of wm (pinned-context wm)))

(defun make-pinned-wm (&rest arguments
                       &key (pinned (floats-in-box (boxed-window :p)))
                         pinned-focus &allow-other-keys)
  "A WM as MAKE-TEST-WM builds it from ARGUMENTS, whose pinned context's cell
floats PINNED, in the form MAKE-TEST-WM takes :FLOATING, by default one adopted
float whose proxy is :P; the first seat focuses PINNED-FOCUS, windows, in order
in the pinned cell. Every window the pinned cell holds is registered with the
WM, after those the ARGUMENTS' caller registered. A test reads them back through
PINNED-CELL."
  (let* ((wm (apply #'make-test-wm
                    (alexandria:remove-from-plist arguments :pinned :pinned-focus)))
         (cell (pinned-cell wm)))
    (add-floats cell pinned)
    (focus-in-order (first (wm-seats wm)) cell pinned-focus)
    (apply #'register-windows wm (append (wm-windows wm) (cell-windows cell)))
    wm))

(defun pinned-window (wm)
  "The one window WM's pinned context holds, tiled or floating."
  (first (cell-windows (pinned-cell wm))))

(defparameter *moved-box* '(1/8 1/8 1/3 1/3)
  "A box that is not *FLOAT-BOX*: where a test moves a float.")

(defun move-float (wm context window &optional (box *moved-box*))
  "Move WINDOW's float in CONTEXT to BOX, a list of fractions, as a drag or a key does."
  (write-float-box wm (cell-of wm context) window nil
                   (constantly (apply #'rect box))))

(defun pinned-p (wm window)
  "True when WM's pinned context holds WINDOW, floating or tiled."
  (and (cell-holds-window-p (pinned-cell wm) window) t))

;;; Pads (SL-030): a context outside the sequence that is not the pin, found by
;;; name with ENSURE-PAD. A test that needs one builds its WM with MAKE-PAD-WM.

(defun recording-spawn ()
  "A pad definition's spawn function, and a function of no arguments answering
how many times it has been called: (VALUES SPAWN LAUNCHES). A test defines its
pad with SPAWN and reads LAUNCHES after a command has run."
  (let ((count 0))
    (values (lambda () (incf count))
            (lambda () count))))

(defun pad-command-wm (&key (windows (adopted-windows :a :b)))
  "A WM for a pad command that acts beside a workspace: WINDOWS tiled in the
current context, the first of them focused, the pinned context empty and no pad
made yet. The output is 100 by 100. Return the WM."
  (let ((wm (make-pinned-wm :tree (list* 'share-h nil windows)
                            :focus (list (first windows))
                            :pinned '()
                            :area '(0 0 100 100))))
    (apply #'register-windows wm (append (wm-windows wm) windows))))

(defun make-pad-wm (&rest arguments
                    &key (pad "pad") (pads (floats-in-box (boxed-window :pad-float)))
                      &allow-other-keys)
  "A WM as MAKE-PINNED-WM builds it from ARGUMENTS, whose pad, a context of role
:PAD named PAD, a non-empty string, floats PADS, in the form MAKE-TEST-WM takes
:FLOATING, by default one adopted float whose proxy is :PAD-FLOAT. ENSURE-PAD
makes the pad, so it is one of the WM's overlays beside the pinned context; a
test reads it back with (FIND-CONTEXT WM PAD) and its cell with CELL-OF.
Every window of every context of the WM is registered, once each."
  (let* ((wm (apply #'make-pinned-wm
                    (alexandria:remove-from-plist arguments :pad :pads)))
         (cell (cell-of wm (ensure-pad pad wm))))
    (add-floats cell pads)
    (apply #'register-windows
           wm (remove-duplicates (append (wm-windows wm)
                                         (mapcan (lambda (context)
                                                   (cell-windows (cell-of wm context)))
                                                 (all-contexts wm)))
                                 :test #'eq))))

(defun placed-window-wm (places &key hidden focused-p (seats (list (make-seat :seat)))
                                  (area '(0 0 100 100)))
  "A WM whose current context tiles a window a, with a window x in each of PLACES:
:TILE or :FLOAT, in the current context; :OTHER-TILE or :OTHER-FLOAT, in the
context \"other\"; :PIN, a float of the pinned context; :PINNED-TILE, a tile of it, which
is never drawn; :PAD, in the pad \"pad\". HIDDEN are the tiers hidden: :FLOATS,
:PINNED and :OTHER, the other context's floats. Every one of SEATS has its
keyboard on a, or with FOCUSED-P the last has it on x where the display shows x;
the pad is shown only then. An error when that seat's is not there. Returns the
WM, a, x and the other context."
  (destructuring-bind (a x) (adopted-windows :a :x)
    (flet ((in (place) (and (member place places) (list x)))
           (floated (place) (and (member place places) (floats-in-box x))))
      (let* ((wm (make-pad-wm :seats seats :area area
                              :tree (list* 'share-h nil a (in :tile))
                              :floating (floated :float)
                              :pinned (floated :pin) :pads (floated :pad)
                              :contexts (list (list :name "other"
                                                    :tree (list* 'share-h nil (in :other-tile))
                                                    :floating (floated :other-float)))))
             (other (find-context wm "other"))
             (seat (car (last seats))))
        (when (in :pinned-tile)
          (edit-tree (pinned-cell wm) (constantly (tree-of (list 'share-h nil x))))
          (register-also wm x))
        (dolist (tier hidden)
          (if (eq tier :other)
              (setf (context-floats-shown-p other) nil)
              (setf (tier-shown-p tier wm) nil)))
        (dolist (each seats)
          (take-focus each a wm))
        (when focused-p
          (when (in :pad)
            (summon-pad (find-context wm "pad") seat wm))
          (take-focus seat x wm))
        (unless (eq (if focused-p x a) (keyboard-focus seat wm))
          (error "The keyboard is not on ~:[a~;x~]." focused-p))
        (values wm a x other)))))

(defun keyboard-context (wm &optional (seat (wm-seat wm)))
  "The context of the cell that has SEAT's keyboard, the primary seat's by default."
  (cell-context wm (nth-value 1 (keyboard-focus seat wm))))

(defun base-pad-wm (base pad &key pin (shown t))
  "A WM for a command on a pad's window. BASE, a list of windows, tiles in the
current context, the first of them focused; PAD, a list, floats in its pad, a
context named \"pad\" outside the sequence; PIN, a list, floats in the pinned
context, nothing by default. SHOWN summons the pad and leaves the primary
seat's keyboard on the last of PAD, the pad's front float. The output is 100 by
100. Return the WM, the pad context and the primary seat."
  (let* ((wm (make-pad-wm :tree (and base (list* 'share-h nil base))
                          :focus (and base (list (first base)))
                          :pinned (apply #'floats-in-box pin)
                          :pads (apply #'floats-in-box pad)
                          :area '(0 0 100 100)))
         (context (find-context wm "pad"))
         (seat (wm-seat wm)))
    (when shown
      (summon-pad context seat wm)
      (when pad
        (take-focus seat (car (last pad)) wm)))
    (values wm context seat)))

(defun floating-in-p (wm context window)
  "True when WINDOW floats in CONTEXT's cell in WM, rather than tiling there or absent."
  (and (floating-entry (cell-floating (cell-of wm context)) window) t))

(defun pinned-base-wm (&key (form '(share-h () a b c))
                            (pins (list (list 'p *float-box*)))
                            floating contexts
                            base-focus
                            (pinned-focus (mapcar #'first pins))
                            (area '(0 0 1000 600)))
  "A WM over AREA whose presented cell holds the tree literal FORM and floats
FLOATING, whose one seat focused there on BASE-FOCUS, the first window of FORM's
order by default, and whose pinned context floats PINS, each (NAME BOX): a
window FORM also names stands in both cells, so its pin covers its tile. The
seat then focuses PINNED-FOCUS, names, by default every pin, the last of which
has the keyboard; NIL leaves the keyboard where BASE-FOCUS put it. FLOATING and
CONTEXTS, the contexts after the current one, are name literals too: FLOATING
entries are (NAME BOX [MARKS]) as PINS are (NAME BOX), and each of CONTEXTS is a
plist of :TREE, a tree literal, :FLOATING as FLOATING, :FOCUS names, the most
recent last, and :NAME. Return the WM."
  (let* ((order (tree-windows (tree-of form)))
         (names (remove-duplicates (append order (mapcar #'first floating)
                                           (mapcar #'first pins) pinned-focus
                                           (loop for spec in contexts
                                                 append (append (when (getf spec :tree)
                                                                  (tree-windows
                                                                   (tree-of (getf spec :tree))))
                                                                (mapcar #'first
                                                                        (getf spec :floating)))))
                                   :from-end t))
         (windows (apply #'windows-by-name names))
         (wm (make-pinned-wm
              :tree (sublis windows form)
              :floating (sublis windows floating)
              :focus (list (cdr (assoc (or base-focus (first order)) windows)))
              :pinned (sublis windows pins)
              :pinned-focus (sublis windows pinned-focus)
              :contexts (loop for spec in contexts
                              collect (list :tree (sublis windows (getf spec :tree))
                                            :floating (sublis windows (getf spec :floating))
                                            :focus (windows-named (getf spec :focus) windows)
                                            :name (getf spec :name)))
              :area area)))
    (apply #'register-windows wm (mapcar #'cdr windows))))

(defun pin-next-wm (&key (form '(share-h () a c))
                         floating
                         (pins (list (list 'p *float-box*)))
                         (next-form '(share-h () d))
                         (next-name "n")
                         base-focus
                         (pinned-focus (mapcar #'first pins))
                         (area '(0 0 1000 600)))
  "A PINNED-BASE-WM of FORM, FLOATING and PINS whose sequence holds, after the
current context, one more, named NEXT-NAME, which tiles NEXT-FORM: the context
the move commands step to. The keyboard is on PINNED-FOCUS, every pin by
default, so the commands act on the pin."
  (pinned-base-wm :form form :floating floating :pins pins :base-focus base-focus
                  :pinned-focus pinned-focus :area area
                  :contexts (list (list :tree next-form :name next-name))))

(defun pin-toggle-wm (state)
  "A PIN-NEXT-WM in STATE: :TILED, the base tiles the pin; :FLOATING, the base
floats it and tiles no tile of it; :ABSENT, the base does not hold it. Either
way the base remembers a, not the pin, before the pin takes the keyboard."
  (ecase state
    (:tiled (pin-next-wm :form '(share-h () a p c)))
    (:floating (pin-next-wm :floating (list (list 'p *float-box*))))
    (:absent (pin-next-wm))))

;;; A window a higher tier holds is passed over: the base never takes the
;;; keyboard to it, for that would hand it to the pin (EX-3).

(defun covered-tile-wm ()
  "A WM whose base tiles a, b and c, b's place held by its pin, focused on a."
  (pinned-base-wm :pins (list (list 'b *float-box*)) :pinned-focus nil))

(defun shown-state (wm)
  "What a command must leave as it was while a pin has the keyboard: the trees of
WM's two shown cells, its seat's selection and keymap, and the base cell's
floating list, as a list. The pin's own box is not in it: a move acts on the pin."
  (let ((seat (first (wm-seats wm))))
    (list (cell-tree (presented-cell wm)) (cell-tree (pinned-cell wm))
          (seat-selection seat) (seat-keymap seat)
          (cell-floating (presented-cell wm)))))

(defun is-shown-state-kept (wm state command &rest arguments)
  "Check COMMAND, a symbol naming a command, called with ARGUMENTS on WM, leaves
every part of STATE as SHOWN-STATE read it before."
  (apply #'run-command wm (symbol-function command) arguments)
  (is (eq (first state) (cell-tree (presented-cell wm)))
      "~S edited the base cell's tree" command)
  (is (eq (second state) (cell-tree (pinned-cell wm)))
      "~S edited the pinned cell's tree" command)
  (is (eq (third state) (seat-selection (first (wm-seats wm))))
      "~S changed the seat's selection" command)
  (is (eq (fourth state) (seat-keymap (first (wm-seats wm))))
      "~S entered or left a mode" command)
  (is (equalp (fifth state) (cell-floating (presented-cell wm)))
      "~S edited the base cell's floats" command))

(defun committed-run-behind-pin-wm (&key (form '(share-h () a b c))
                                         (pins (list (list 'p *float-box*)))
                                         (run '(b c)))
  "A PINNED-BASE-WM whose seat made a run of RUN, names, in the base cell —
checked there — and then took the keyboard to the first pin, so the run stands
committed behind it."
  (let* ((wm (pinned-base-wm :form form :pins pins :pinned-focus nil))
         (seat (first (wm-seats wm)))
         (base (presented-cell wm)))
    (take-focus seat (window-in wm (first run)) wm)
    (run-command wm #'start-span)
    (dotimes (i (1- (length run)))
      (run-command wm #'span-forward))
    (is (equal run (mapcar #'window-proxy
                           (selected-windows (seat-selection seat)
                                             (cell-tree base)
                                             (seat-focus seat base)
                                             (seat-stored-history seat))))
        "fixture: the seat has not a run of ~S in the base" run)
    (take-focus seat (pinned-window wm) wm)
    wm))

(defun register-also (wm &rest windows)
  "Register WINDOWS with WM after those its fixture registered; return WM."
  (apply #'register-windows wm (append (wm-windows wm) windows)))

(defun cross-tier-switcher-wm ()
  "A WM for the switcher across tiers: base A and B, a context \"web\" holding D,
and a pinned cell floating P and B. The primary seat's base focus is A, the pin
remembers P and B, and D is the most recent occurrence in the unshown web cell.
The switcher therefore offers A, B (once, from the pin) and P, with A first;
FOCUS-LAST takes B in the pin."
  (destructuring-bind (a b d p) (adopted-windows :a :b :d :p)
    (let* ((wm (make-pinned-wm
                :tree (list 'share-h nil a b)
                :focus (list a b)
                :contexts (list (list :tree (list 'share-h nil d)
                                      :focus (list d) :name "web"))
                :pinned (floats-in-box p b)
                :pinned-focus (list p b)
                :area '(0 0 100 100)))
           (seat (first (wm-seats wm)))
           (web (cell-of wm "web")))
      (register-also wm d)
      (focus-in-order seat web (list d))
      wm)))

(defun float-candidate-switcher-wm ()
  "A WM for the switcher whose candidate is a float: base A, and F floating in
it. A is the most recent focus (MAKE-TEST-WM's :FOCUS lists most recent last);
F was focused just before A, which is why F is the candidate. The primary seat's
switch is already started, so its candidate is F, which the base shows, and A
held the keyboard before it. Return the WM and, as multiple values, A and F."
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let* ((wm (register-also
                (make-pinned-wm :tree (list 'share-h nil a)
                                :focus (list f a)
                                :floating (floats-in-box f)
                                :pinned nil
                                :area '(0 0 100 100))
                a f))
           (seat (wm-seat wm)))
      (run-command-as wm seat #'switch-window)
      (values wm a f))))

(defun proxied-window (node)
  "An adopted window whose proxy is a river_window_v1 object connected to
nothing, NODE its node: river's event handlers dispatch on the proxy's class."
  (adopted-window (make-instance 'rwm:river-window-v1) node))

(defun wm-with-output (wm proxy &optional (width 100) (height 50))
  "WM with an output at the origin, WIDTH by HEIGHT, whose proxy is PROXY; return WM. The
focused monitor is connected by it, unless it has an output already or this one no size."
  (let* ((monitor (focused-monitor wm))
         (output (sized-output width height
                               :monitor (and (plusp width) (not (monitor-output monitor))
                                             monitor))))
    (setf (output-proxy output) proxy)
    (push output (wm-outputs wm))
    wm))

(defun wm-with-minter (minter)
  "A WM that MINTER serves, with the default context and cell: none is passed."
  (make-instance 'wm :minter minter))

(defun on-screen-plan (wm)
  "The plan WM's current cell stores: what is on screen."
  (cell-plan (presented-cell wm)))

(defun floatable-wm (tiles &key focus floating (policy :after-focused))
  "A WM whose current cell tiles TILES, windows, in a SHARE-H and floats FLOATING,
a list of (WINDOW BOX [MARKS]) as for MAKE-TEST-WM; the primary seat focuses
FOCUS, windows, the most recent last. One laid-out output, :OUT, 800 by 600.
The context places a window entering its tree by POLICY. Every window is
registered with the WM."
  (let ((wm (wm-with-output
             (make-test-wm :tree (list* 'share-h nil tiles) :focus focus
                           :floating floating)
             :out 800 600)))
    (setf (context-new-window-policy (current-context wm)) policy)
    (apply #'register-windows wm (append tiles (mapcar #'first floating)))))

(defun primary-focus (wm)
  "The window the primary seat of WM has the keyboard on, or NIL: its
KEYBOARD-FOCUS, in the pinned cell as readily as in the current one."
  (keyboard-focus (first (wm-seats wm)) wm))

(defun keyboard-focus-tier (wm)
  "The tier of WM's composed display that holds the primary seat's
KEYBOARD-FOCUS window in its cell, or NIL."
  (multiple-value-bind (window cell) (keyboard-focus (primary-seat wm) wm)
    (and window cell
         (find-if (lambda (tier)
                    (and (eq cell (tier-cell tier))
                         (member window (tier-windows tier) :test #'eq)))
                  (wm-tiers wm)))))

(defun is-keyboard-focus-drawn (wm &optional (note "the primary seat's keyboard focus"))
  "Check that the primary seat's KEYBOARD-FOCUS window is placed and visible in
its cell's tier plan, read through WM-TIERS. NOTE says which step this follows."
  (multiple-value-bind (window cell) (keyboard-focus (primary-seat wm) wm)
    (is-true window "~A: there is no keyboard focus" note)
    (when window
      (let ((tier (keyboard-focus-tier wm)))
        (is-true tier "~A: ~A is not held by its cell's tier"
                 note (window-proxy window))
        (when tier
          (let ((placement (plan-placement (tier-plan tier) window)))
            (is-true placement "~A: ~A is not placed in the ~A tier plan"
                     note (window-proxy window) (tier-layer tier))
            (is-true (and placement (placement-visible-p placement))
                     "~A: ~A is placed but hidden in the ~A tier plan"
                     note (window-proxy window) (tier-layer tier))))))
    (values window cell)))

(defun shown-tier-plan (wm cell layer)
  "The plan CELL's LAYER draws in WM's composed display, or NIL."
  (let ((tier (find-if (lambda (tier)
                         (and (eq cell (tier-cell tier))
                              (eq layer (tier-layer tier))))
                       (wm-tiers wm))))
    (and tier (tier-plan tier))))

(defun layered-wm (focus &key (tiles '(:a :b :c)) (floats '(:f :g :h)))
  "A FLOATABLE-WM of the windows named TILES, tiled, and FLOATS, floating in that
stored order. The primary seat focuses the names in FOCUS, the most recent
last."
  (let ((by-name (apply #'windows-by-name (append tiles floats))))
    (floatable-wm (windows-named tiles by-name)
                  :floating (apply #'floats-in-box (windows-named floats by-name))
                  :focus (windows-named focus by-name))))

(defun focused-name (wm)
  "The name of the window the primary seat of WM focuses, or NIL."
  (let ((window (primary-focus wm)))
    (and window (window-proxy window))))

(defun forget-windows (wm windows)
  "FORGET-OCCURRENCES of WM for WINDOWS, as its reap and detach paths do."
  (forget-occurrences wm (lambda (occurrence)
                           (member (occurrence-window occurrence) windows))))

(defun report-closed-through-river (wm window)
  "Deliver river's closed event for WINDOW to WM through its handler, with *WM*
bound as on the WM thread. The window is marked closed; the next manage sequence
reaps it."
  (let ((*wm* wm))
    (rwm:river-window-v1-closed (window-proxy window))))

(defun send-river-event (wm event object &rest arguments)
  "Deliver river's EVENT, a generic function of OBJECT, a protocol object, and
ARGUMENTS, to WM through its handler, with *WM* bound as on the WM thread."
  (let ((*wm* wm))
    (apply event object arguments)))

(defun deliver-window-event (wm event window &rest arguments)
  "SEND-RIVER-EVENT for the river_window_v1 of WINDOW."
  (apply #'send-river-event wm event (window-proxy window) arguments))

(defun tree-children (tree)
  "Every child of TREE, depth first, containers' children after their own."
  (mapcan (lambda (child)
            (cons child (when (container-p (child-item child))
                          (tree-children (child-item child)))))
          (container-children tree)))

(defun window-marks (tree window)
  "The marks of WINDOW's child in TREE."
  (child-marks (find window (tree-children tree) :key #'child-item)))

(defun mark-in-cell (cell window zoom mark)
  "Give WINDOW's occurrence in CELL the mark MARK, a zoom-mark or NIL, for ZOOM."
  (edit-marks cell window (lambda (marks) (with-mark marks zoom mark))))

(defun mark-in-every-cell (wm window zoom mark)
  "Give WINDOW's occurrence in each cell of WM that holds it the mark MARK, a
zoom-mark or NIL, for ZOOM."
  (dolist (cell (window-cells wm window))
    (mark-in-cell cell window zoom mark)))

(defun marks-in-cells (wm window zoom)
  "The mark ZOOM has on WINDOW's occurrence in each cell of WM that holds it, tiled
or floating, in WM's context order: a list of zoom-marks and NILs."
  (mapcar (lambda (cell)
            (getf (occurrence-marks (cell-tree cell)
                                    (cell-floating cell)
                                    window)
                  zoom))
          (window-cells wm window)))

(defun context-names (wm)
  "The name of each context of WM, in sequence order: a string or NIL."
  (mapcar #'orrery.wm::context-name (context-sequence wm)))

(defun cell-tree-form (cell)
  "The literal for CELL's tree."
  (tree-form (cell-tree cell)))

(defun floating-list-of (entries)
  "A floating list from ENTRIES, each (ITEM . MARKS): the entry for ITEM, a window
or the literal of a container, with those marks, at weight 1."
  (mapcar (lambda (entry) (child (item-of (car entry)) 1 (cdr entry))) entries))

(defun floating-list-form (floating)
  "The literal for FLOATING, a floating list: ((ITEM . MARKS) ...), in stored
order. The inverse of FLOATING-LIST-OF."
  (mapcar (lambda (entry) (cons (item-form (child-item entry)) (child-marks entry)))
          floating))

(defun floating-form (cell)
  "The literal for CELL's floating list, as for FLOATING-LIST-FORM."
  (floating-list-form (cell-floating cell)))

(defun adopted-windows (&rest names)
  "One adopted window for each of NAMES, keywords: its proxy is the name and its
node the name with -NODE."
  (mapcar (lambda (name)
            (adopted-window name (intern (format nil "~A-NODE" name) :keyword)))
          names))

(defun windows-of-app (app-id &rest names)
  "ADOPTED-WINDOWS of NAMES, each with the app id APP-ID, a string."
  (let ((windows (apply #'adopted-windows names)))
    (dolist (window windows windows)
      (setf (orrery.wm::window-app-id window) app-id))))

(defun windows-by-name (&rest names)
  "An alist of each of NAMES, symbols, and its adopted window (ADOPTED-WINDOWS):
SUBLIS it over a tree literal to give a WM windows that river requests can name,
and read them back with WINDOW-IN."
  (pairlis names (apply #'adopted-windows names)))

(defun windows-named (names by-name)
  "The window each of NAMES, symbols, designates, in that order, through BY-NAME,
an alist as WINDOWS-BY-NAME gives: what a fixture tiles, floats or focuses when
one of its options takes window names. Signals when BY-NAME designates none of
NAMES. Read one window back from a WM with WINDOW-IN."
  (loop for name in names
        for window = (cdr (assoc name by-name))
        do (unless window
             (error "No window named ~S; the fixture has ~S."
                    name (mapcar #'car by-name)))
        collect window))

(defun window-in (wm name)
  "The window of WM's current cell, tiled or floating, whose proxy is NAME."
  (find name (cell-windows (presented-cell wm)) :key #'window-proxy))

(defun closing-item (&rest windows)
  "A mailbox item that has river close WINDOWS."
  (lambda ()
    (dolist (window windows)
      (setf (window-closed-p window) t))))

(defun membership-state (wm)
  "What a membership operation may change in WM, as data: for each cell, in the
WM's list order, its tree literal, its floating literal, the primary seat's
focus history there and the cell's hint."
  (let ((seat (current-seat wm)))
    (mapcar (lambda (cell)
              (list (cell-tree-form cell) (floating-form cell)
                    (seat-focus-history seat cell) (hint-data (cell-hint cell))))
            (wm-cells wm))))

(defun context-state (wm)
  "What a context command may change in WM, as data: the contexts in sequence and
in recency order, the current one first, the overlays, the name and attributes of
every context, and MEMBERSHIP-STATE, which holds the focus. Compare with EQUAL."
  (list (context-sequence wm)
        (recent-contexts wm)
        (copy-list (orrery.wm::wm-overlays wm))
        (mapcar (lambda (context)
                  (list (orrery.wm::context-name context)
                        (copy-attribute-record
                         (orrery.wm::context-extension-record context))))
                (orrery.wm::all-contexts wm))
        (membership-state wm)))

(defun error-text (function &rest arguments)
  "The text of the error calling FUNCTION on ARGUMENTS signals, or NIL."
  (handler-case (progn (apply function arguments) nil)
    (error (condition) (princ-to-string condition))))

(defun wm-on-another-thread (&optional (wm (make-test-wm)))
  "WM, a test WM unless given one, made to have another thread as its thread,
already finished."
  (let ((thread (sb-thread:make-thread (lambda ()))))
    (sb-thread:join-thread thread)
    (setf (wm-thread wm) thread)
    wm))

(defun identified-window (id &key (adopted-p t) identifier)
  "A window with the id ID, adopted unless ADOPTED-P is NIL (as river announced
it, not yet adopted), and river's IDENTIFIER, a string, when one is given. No
proxy: it is not registered with any WM."
  (let ((window (make-window nil nil id)))
    (when adopted-p
      (setf (orrery.wm::window-new-p window) nil))
    (when identifier
      (setf (window-identifier window) identifier))
    window))

(defun tagged-wm ()
  "A WM for finding windows by their attributes. Its home context tiles \"a\"
(no record; the seat focuses it), \"b\" (project=acme), \"d\" and \"c\" (both
project=orrery; \"c\" also a two-string target and a note holding a tab). \"o\"
is an orphan (project=lost), \"z\" closed (project=gone) and \"n\" not yet
adopted (project=new). River announced them in the order a b c d o z n, which
is not the tree's."
  (flet ((tagged (id record &key (adopted-p t))
           (let ((window (identified-window id :adopted-p adopted-p)))
             (setf (orrery.wm::window-attributes window) record)
             window)))
    (let ((a (tagged "a" '()))
          (b (tagged "b" '(("project" . "acme"))))
          (c (tagged "c" `(("note" . ,(tab-joined "x" "y"))
                           ("project" . "orrery")
                           ("target" "1" "2"))))
          (d (tagged "d" '(("project" . "orrery"))))
          (o (tagged "o" '(("project" . "lost"))))
          (z (tagged "z" '(("project" . "gone"))))
          (n (tagged "n" '(("project" . "new")) :adopted-p nil)))
      (setf (orrery.wm::window-closed-p z) t)
      (register-windows (make-test-wm :tree (list 'share-h nil a b d c)
                                      :focus (list a))
                        a b c d o z n))))

(defun context-ids (wm)
  "The id of each context of WM, in sequence order."
  (mapcar #'orrery.wm::context-id (context-sequence wm)))

(defun hint-data (hint)
  "HINT, an insertion hint or nil, as the list (TARGET SIDE), for comparing."
  (and hint (list (hint-target hint) (hint-side hint))))

(defun cell-form (wm)
  "The literal for the tree of WM's cell."
  (tree-form (cell-tree (presented-cell wm))))

(defun named-by-proxy (windows form)
  "FORM with each of WINDOWS written as its proxy, the name WINDOWS-BY-NAME gave it."
  (sublis (mapcar (lambda (window) (cons window (window-proxy window))) windows)
          form))

(defun cell-proxy-form (cell)
  "The literal for the tree of CELL with each window written as its proxy, the
name WINDOWS-BY-NAME gave it."
  (let ((tree (cell-tree cell)))
    (named-by-proxy (tree-windows tree) (tree-form tree))))

(defun proxy-form (wm)
  "The literal for the tree of WM's cell with each window written as its proxy."
  (cell-proxy-form (presented-cell wm)))

(defun run-command (wm command &rest arguments)
  "Call COMMAND with ARGUMENTS and *WM* bound to WM; return its values."
  (let ((*wm* wm))
    (apply command arguments)))

(defun run-command-in-unit (wm command &rest arguments)
  "As RUN-COMMAND, inside the unit a key press runs a command in: a failure
rolls the command back and is reported, not signalled. Return the reports of the
failures stopped (CONTAINED-REPORTS)."
  (nth-value 1 (contained-reports
                (lambda ()
                  (call-unit "a command"
                             (lambda () (apply #'run-command wm command arguments)))))))

(defun rename-current-context (wm)
  "Name WM's current context \"renamed\", as an edit a unit may make and a rollback
undo; read it back with CONTEXT-NAMES."
  (name-context wm (current-context wm) "renamed"))

(defun run-posted-work (wm)
  "Run each message WM's mailbox holds, oldest first and each contained, with *WM*
bound to WM as on the WM thread."
  (let ((*wm* wm))
    (run-contained "a mailbox message" (take-all (wm-mailbox wm)))))

(defun make-focused-seat (proxy &rest history)
  "A seat whose focus history is HISTORY, most recent first, in *BARE-CELL*."
  (focus-in-order (make-seat proxy) *bare-cell* (reverse history)))

(defun run-command-as (wm seat command &rest arguments)
  "Like RUN-COMMAND, with *SEAT* bound to SEAT, as during that seat's key
press."
  (let ((*seat* seat))
    (apply #'run-command wm command arguments)))

(defun fresh-visible-p (wm window)
  "True when WINDOW is visible in the fresh plan of WM's cell."
  (placement-visible-p (plan-placement (fresh-plan wm) window)))

(defun warnings-from (thunk)
  "Call THUNK, muffling every warning; return the text of each, oldest first,
and, as a second value, the first value THUNK answered: one call answers both
what it said and what it did."
  (let ((texts '())
        (value nil))
    (handler-bind ((warning (lambda (condition)
                              (push (princ-to-string condition) texts)
                              (muffle-warning condition))))
      (setf value (funcall thunk)))
    (values (nreverse texts) value)))

(defun command-warnings (wm command &rest arguments)
  "The text of each warning COMMAND, called with ARGUMENTS on WM, signals."
  (warnings-from (lambda () (apply #'run-command wm command arguments))))

;;; A WM with something selected, for the selection outline.

(defparameter *outline-form* '(share-h () a (share-v () b c))
  "c's container is the share-v one, level 1 above c.")

(defun outline-wm (&key (stale nil) (seats (list (make-seat :primary))) contexts)
  "A WM holding *OUTLINE-FORM* with its plan evaluated from the cell's own
\(stamped) tree under an outline style, its first seat focused on c. With STALE the
root's rule is then changed: the new tree shares the share-v subtree with the
plan's tree, but the stored plan is of the tree before the edit. CONTEXTS as for
MAKE-TEST-WM."
  (let ((wm (make-test-wm :tree *outline-form* :seats seats :focus '(c)
                          :contexts contexts)))
    (replan (presented-cell wm) (cell-inputs (presented-cell wm) (rect 0 0 400 300)
                                             :history '(c) :style (outline-style) :stacking '(c)))
    (when stale
      (edit-tree (presented-cell wm) (lambda (old) (tree-set-rule old :root 'share-v))))
    wm))

(defun tier-chromes-of (wm)
  "The flat chrome of each tier of WM's display, bottom to top, as RENDER draws
it, read with *WM* bound as on the WM thread."
  (run-command wm (lambda ()
                    (mapcar #'joined-chrome
                            (multiple-value-call #'orrery.wm::tier-chrome wm (wm-tiers wm)
                              (shown-focus (primary-seat wm) wm))))))

(defun desired-chrome-of (wm)
  "The chrome WM asks for, flat: TIER-CHROMES-OF joined."
  (joined-chrome (tier-chromes-of wm)))

(defun outline-strips (wm)
  "The (index edge) of each (:selection index edge) item WM's desired chrome asks for."
  (loop for item in (desired-chrome-of wm)
        for key = (chrome-item-key item)
        when (eq :selection (chrome-key-kind key))
          collect (rest key)))

(defun selected-container (wm &optional (seat (first (wm-seats wm))))
  "The container SEAT's selection, by default the first seat's, stands for in
WM's current cell, or NIL when the selection stands for no container."
  (call-with-selection #'outlined-container seat (presented-cell wm)))

(defun session-wm (river-version)
  "A WM whose window manager global river bound at RIVER-VERSION."
  (make-test-wm :manager (river-manager river-version)))

;;; A WM for moving a container between contexts: the current context is the
;;; source, a context named "dest" the destination.

(defparameter *moving-windows* '(:a :b :c :d :e :g :x :y :f)
  "The windows a CONTAINER-MOVE-WM registers, by name.")

(defparameter *moving-source*
  '(share-h () :a (master-stack (:ratio 3/5) :b (share-v () :c :d) :g) :e)
  "The source tree of a CONTAINER-MOVE-WM: the master-stack, its root's second
child, is the container the tests move; it holds :b :c :d :g in tree order.")

(defun container-move-wm (&key (source-tree *moving-source*) source-focus
                            destination-tree destination-floating destination-focus
                            (policy :last) (seats (list (make-seat :one))) minter)
  "A WM of two contexts, every window of *MOVING-WINDOWS* registered. The current
context, the source, tiles SOURCE-TREE and the context named \"dest\", the
destination, DESTINATION-TREE and floats the windows named in DESTINATION-FLOATING.
The trees are literals of window names; SOURCE-FOCUS and DESTINATION-FOCUS name
the windows the first seat focuses in each, the most recent last. The destination
places an arriving window by POLICY (STD-001). SEATS and MINTER as for MAKE-TEST-WM. The WM
is built with *DEFAULT-RULE* bound, so its blank cells read no shipped default."
  (let ((by-name (apply #'windows-by-name *moving-windows*))
        (*default-rule* 'share-h))
    (flet ((literal (form) (sublis by-name form)))
      (let ((wm (make-test-wm
                 :tree (literal source-tree)
                 :focus (windows-named source-focus by-name) :seats seats
                 :minter minter
                 :contexts (list (list :tree (literal destination-tree)
                                       :focus (windows-named destination-focus by-name)
                                       :floating (apply #'floats-in-box
                                                        (windows-named
                                                         destination-floating by-name))
                                       :name "dest")))))
        (setf (context-new-window-policy (find-context wm "dest")) policy)
        (apply #'register-windows wm (mapcar #'cdr by-name))))))

(defun registered-windows (wm &rest names)
  "The windows of WM whose proxies are NAMES, in that order."
  (mapcar (lambda (name) (find name (wm-windows wm) :key #'window-proxy)) names))

(defun destination-context (wm)
  "The context named \"dest\" in WM."
  (find-context wm "dest"))

(defun destination-cell (wm)
  "The cell of WM's destination context."
  (cell-of wm (destination-context wm)))

(defun moving-container (wm)
  "The container of WM's source tree that the tests move: the root's second child."
  (child-item (second (container-children (cell-tree (presented-cell wm))))))

(defun move-container (wm &key (seat (current-seat wm)) (container (moving-container wm))
                            (destination (destination-context wm))
                            (source (current-context wm)))
  "MOVE-ITEMS in WM: by default the commanding SEAT is the primary seat,
CONTAINER the one MOVING-CONTAINER names, from the current context to the
destination."
  (move-items wm (list container) :seat seat :destination destination :source source))

(defun move-items (wm items &key (seat (current-seat wm))
                          (destination (destination-context wm))
                          (source (current-context wm)))
  "MOVE-ITEMS-TO-CELL of ITEMS in WM: by default for the commanding SEAT,
the primary seat, from the current context to the destination."
  (move-items-to-cell wm seat items (cell-of wm destination) (cell-of wm source)))

(defun tree-container-ids (tree)
  "The id of TREE's root and of every container below it."
  (cons (container-id tree)
        (loop for child in (tree-children tree)
              when (container-p (child-item child))
                collect (container-id (child-item child)))))

(defun stale-history-entries (wm)
  "The history entries of WM's seats that name a window their cell does not
hold, as (SEAT-PROXY CELL WINDOW-PROXY) lists: none when every entry is held
\(DEC-095)."
  (loop for seat in (wm-seats wm)
        append (loop for occurrence in (seat-history seat)
                     for cell = (occurrence-cell occurrence)
                     for window = (occurrence-window occurrence)
                     unless (cell-holds-window-p cell window)
                       collect (list (seat-proxy seat) cell (window-proxy window)))))

(defun seat-histories (wm)
  "The history of each of WM's seats in each of its cells, as proxy names: what an unwind that
changed nothing leaves equal."
  (loop for seat in (wm-seats wm)
        collect (mapcar (lambda (cell) (seat-history-names seat cell))
                        (wm-cells wm))))

(defun seat-history-names (seat cell)
  "The proxy of each window SEAT has focused in CELL, most recent first."
  (mapcar #'window-proxy (seat-focus-history seat cell)))

(defun hint-destination (wm name &optional (side :bottom))
  "Give WM's destination cell an insertion hint on the window named NAME."
  (set-hint (destination-cell wm) (first (registered-windows wm name)) side))

;;; The commands on the selected item: the one seat, a selection made with
;;; select-parent, a switch that is previewing.

(defun wm-seat (wm)
  "The one seat of WM."
  (first (wm-seats wm)))

(defun select-up (wm levels &optional seat)
  "Run select-parent LEVELS times on WM, as SEAT; return WM."
  (dotimes (i levels wm)
    (run-command-as wm seat #'select-parent)))

(defun outlined-move-wm (levels &rest container-move-wm-arguments)
  "A CONTAINER-MOVE-WM of CONTAINER-MOVE-WM-ARGUMENTS whose primary seat has
outlined the container LEVELS above the window it focuses in the source."
  (select-up (apply #'container-move-wm container-move-wm-arguments) levels))

(defun start-switching (seat cell)
  "Start the switcher on SEAT, previewing the previous window in CELL, through
ENTER-MODE as a key press does; return SEAT."
  (enter-mode seat '*test-release-keymap*
              (start-switch (history-in (seat-history seat) cell)))
  seat)

(defun start-stepping (seat cell subject)
  "Start a step on SEAT in CELL on SUBJECT, a window or a container, through
ENTER-MODE as a key press does; return SEAT. A container is held by its id
\(STEP-ONTO)."
  (enter-mode seat '*test-release-keymap* (step-onto subject cell))
  seat)

(defun start-previewing (wm seat gesture name)
  "Start GESTURE, :switch or :step, on SEAT, previewing the window NAME of WM where the
display shows it, through ENTER-MODE as a key press does. An error when it previews
another."
  (let ((window (called wm name)))
    (flet ((previewed-p ()
             (let ((candidate (pending-candidate seat wm)))
               (and candidate (eq window (occurrence-window candidate))))))
      (ecase gesture
        (:step (start-stepping seat (showing-cell window wm) window))
        (:switch
         (enter-mode seat '*test-release-keymap* (start-switch (switch-occurrences seat wm)))
         (loop repeat (length (wm-windows wm))
               until (previewed-p)
               do (step-switch seat :next))))
      (unless (previewed-p)
        (error "The ~(~A~) does not preview ~S." gesture name)))))

(defun start-pad-switch (wm windows)
  "Start a switch on WM's seat in its pad cell among WINDOWS, most recent last;
return the switch. While the pad is hidden the switch previews nothing shown, so
any departures end it."
  (let ((cell (cell-of wm "pad"))
        (seat (wm-seat wm)))
    (focus-in-order seat cell windows)
    (start-switching seat cell)
    (seat-switch seat)))

(defun preview-candidate (wm)
  "Start the switcher on the primary seat of WM, previewing its previous window;
return WM."
  (start-switching (wm-seat wm) (presented-cell wm))
  wm)

;;; Window claims (SL-030): a window river announced and orrery has not adopted
;;; yet, the predicate that claims it, the box it took, and the pad's claim.

(defun arriving-window (wm app-id &key proxy node id)
  "A window river announced to WM: new, in no cell, at the end of WM's windows,
whose app id is APP-ID, a string. PROXY and NODE name it, by default keywords
made from APP-ID and how many windows WM already had, so one test may announce
several for one app id. ID, a string, is its orrery id, when a test names it."
  (let* ((count (length (wm-windows wm)))
         (window (make-window (or proxy (intern (format nil "~A-PROXY-~D" app-id count)
                                                :keyword))
                              (or node (intern (format nil "~A-NODE-~D" app-id count)
                                               :keyword))
                              id)))
    (setf (orrery.wm::window-app-id window) app-id)
    (setf (wm-windows wm) (append (wm-windows wm) (list window)))
    window))

(defun send-activation (wm window &optional (token "token"))
  "River tells WM that WINDOW asked to be activated with TOKEN: WM records it for
its next release step."
  (window-activation-requested wm window token))

(defun app-id-p (app-id)
  "A window claim's predicate: true of the window whose app id is APP-ID, a
string."
  (lambda (window) (equal app-id (orrery.wm::window-app-id window))))

(defun floating-box-form (wm context window)
  "WINDOW's floating box in CONTEXT's cell in WM as (x y width height), or NIL when it
does not float there. A box is a rect, as every other writer of a child's box stores
(SL-030 F-1): a list is not a box, so reading one's slots here fails the test
that stored it rather than passing the list through."
  (let ((box (floating-box (cell-of wm context) window)))
    (and box (rect-form box))))

(defun pad-arrival-claim (pad wm
                          &key (app-id "notes") (box *float-box*) (lifetime 100))
  "Claim in WM, for PAD, the next window whose app id is APP-ID, floating at BOX in
PAD's cell, with PAD-ARRIVAL as its callback: what SHOW-PAD registers when it
launches the pad (design § A pad's claim). The claim is keyed by PAD. Return
it."
  (orrery.wm::add-window-claim
   pad (app-id-p app-id) pad :box box
   :callback (lambda (window) (orrery.wm::pad-arrival pad window wm))
   :lifetime lifetime :wm wm))

;;; Minimised windows and the keyboard (SL-036): several seats, each with a
;;; history of its own, over the three places a window can be shown in.

(defun seated-wm (histories &key (tree '(share-h () :a :b :c)) floats pins pads
                                 there there-floats)
  "A WM with a seat for each of HISTORIES. Windows are named by keywords of one
letter, the proxy and the id of each. TREE is the current context's tree literal, and
FLOATS float over it, PINS in the pinned cell and PADS in the pad \"pad\", which is
shown, each a list of names and container literals. With THERE, a tree literal, a
further context \"there\" tiles it and floats THERE-FLOATS. One name is one window
wherever it stands. A history lists (PLACE NAME...), PLACE being :base, :pins, :pad
or :there, in the order the seat focuses them: its keyboard is on the last."
  (let ((windows (make-hash-table)))
    (labels ((window (name)
               (or (gethash name windows)
                   (setf (gethash name windows) (adopted-window name name 0 0 name))))
             (named (form)
               (cond ((consp form) (cons (named (car form)) (named (cdr form))))
                     ((and (keywordp form) (= 1 (length (symbol-name form))))
                      (window form))
                     (t form)))
             (floated (items) (apply #'floats-in-box (mapcar #'list (named items)))))
      (let ((wm (make-pad-wm :tree (named tree) :floating (floated floats)
                             :pinned (floated pins) :pads (floated pads)
                             :contexts (and there
                                            (list (list :name "there" :tree (named there)
                                                        :floating (floated there-floats))))
                             :seats (loop for index from 1 to (length histories)
                                          collect (make-seat (format nil "seat ~D" index)))
                             :area '(0 0 800 600))))
        (summon-pad (find-context wm "pad") nil wm)
        (loop for seat in (wm-seats wm)
              for history in histories
              do (loop for (place . names) in history
                       do (focus-in-order seat (place-cell wm place)
                                          (mapcar #'window names))))
        wm))))

(defun place-cell (wm place)
  "The cell of WM that PLACE names, as SEATED-WM takes it: :base, :pins, :pad or :there."
  (ecase place
    (:base (presented-cell wm))
    (:pins (pinned-cell wm))
    ((:pad :there) (cell-of wm (string-downcase place)))))

(defun called (wm name)
  "The window of WM whose proxy is NAME, in whatever cell."
  (find name (wm-windows wm) :key #'window-proxy))

(defun keyboards (wm)
  "The name of the window each seat of WM has its keyboard on, or NIL."
  (loop for seat in (wm-seats wm)
        for window = (keyboard-focus seat wm)
        collect (and window (window-proxy window))))

(defun minimise-in (wm place &rest names)
  "Minimise each window of NAMES in WM's PLACE, in order, by MINIMISE-ITEM."
  (dolist (name names)
    (minimise-item wm (place-cell wm place) (called wm name))))

(defun mark-minimised (wm place name &optional (mark :on))
  "Write MARK, :on or NIL, as NAME's minimised mark in WM's PLACE and do nothing
else, so that a reader is seen to work without MINIMISE-ITEM."
  (mark-in-cell (place-cell wm place) (called wm name) :minimised mark))

(defun suppressed-names (cell)
  "The names of CELL's suppressed windows, as SEATED-WM takes them."
  (mapcar #'window-proxy (cell-suppressed-windows cell)))

(defun ask-minimise (wm window)
  "Deliver WINDOW's request to be minimised to WM, and leave what it posts in the
mailbox. WINDOW is lent a river_window_v1 for it, which the handler is a method of,
since a proxy here is often a name."
  (let ((name (shiftf (orrery.wm::window-proxy window)
                      (make-instance 'rwm:river-window-v1))))
    (deliver-window-event wm #'rwm:river-window-v1-minimize-requested window)
    (setf (orrery.wm::window-proxy window) name)))

(defun act-on-minimise (wm window)
  "ASK-MINIMISE, then run WM's mailbox, as the next manage sequence does."
  (ask-minimise wm window)
  (let ((*wm* wm)) (orrery.wm::drain (wm-mailbox wm))))

(defun started (wm &optional (seat (wm-seat wm)))
  "WM after SEAT starts a run in it."
  (run-command-as wm seat #'start-span)
  wm)

;;; What the sends and moves of a floating container share (SL-045), read by tests that
;;; load before t/floating-containers.lisp, where their helpers are.

(defparameter *travel-box* '(1/10 1/5 3/10 2/5)
  "The box of the float that moves: no other float's, and no default.")

(defparameter *float-parts*
  '(((share-h () :a :b :c) :run ((:c)))
    ((share-h () (share-v () :a :b) :c) :container ((:c)))
    ((share-h () (share-v () :a :b) :c) :run ((:c)))
    ((tabbed () (tabbed () :a :b)) :container ()))
  "Each a float, how SELECT-GROUP selects of it a and b, which are only part of it, and
what is left of it without them.")

(defparameter *tiled-selections*
  '(("a run" (share-h () :a :b :c :x) 2 (:a :b) (share-h () :a :b) (share-h () :c :x))
    ("a container" (share-h () (share-v () :a :b) :c :x) :container (:a :b)
     (share-v () :a :b) (share-h () :c :x))
    ("a run of all the root's children" (share-h () :a :b :c) 3 (:a :b :c)
     (share-h () :a :b :c) (share-h ())))
  "Each (LABEL TREE HOW SELECTED FLOAT LEFT): tiles; how SELECT-TILES selects some of them
from a; the names it selects; the float they make; the tiles left.")
