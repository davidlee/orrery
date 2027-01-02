;;;; WMs of several displays: made on them, the keyboard put on one and read back, and
;;;; displays that come and go, with what then holds of the WM. No compositor. One
;;;; monitor, and the cell a context has for it, are fixtures/wm.lisp's.

(in-package #:orrery/tests)

(defparameter *two-outputs* '(("DP-1" (0 0 100 100)) ("DP-2" (100 0 200 100)))
  "Two displays side by side, as MAKE-TEST-WM's :OUTPUTS takes them: DP-1, 100 by 100,
and DP-2, 200 by 100.")

(defun two-monitor-wm (&rest arguments)
  "A WM as MAKE-TEST-WM builds it from ARGUMENTS, on two connected displays side by side:
DP-1, 100 by 100, which its one monitor becomes and which has the focus, and DP-2, 200 by
100, whose cells are blank."
  (apply #'make-test-wm :outputs *two-outputs* arguments))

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

(defun two-cell-web-wm (&rest arguments)
  "A WM on DP-1, focused, and DP-2 whose context \"web\" tiles :W1 on DP-1 and :W2 on DP-2,
and whose current context tiles nothing: (values WM HOST WEB W1 W2), HOST the current
context's cell on DP-1. ARGUMENTS are MAKE-TEST-WM's."
  (destructuring-bind (w1 w2) (adopted-windows :w1 :w2)
    (let* ((wm (register-windows
                (apply #'two-monitor-wm :contexts '((:name "web")) arguments)
                w1 w2))
           (web (find-context wm "web")))
      (tile-last (cell-of wm web "DP-1") w1)
      (tile-last (cell-of wm web "DP-2") w2)
      (values wm (cell-of wm (current-context wm) "DP-1") web w1 w2))))

(defun tiled-displays-wm (focus &rest displays)
  "A WM over DISPLAYS, each (CONNECTOR (x y width height) FORM . FLOATS), as MAKE-TEST-WM's
:outputs: the current context's cell there has the tree of FORM, a blank one when NIL, and
floats each of FLOATS in *FLOAT-BOX*. A symbol is one window, of its keyword's proxy, in
every cell that names it. FOCUS, (CONNECTOR . NAMES), is where the keyboard ends, having
focused NAMES there in order."
  (let* ((names (remove-duplicates
                 (loop for (nil nil form . floats) in displays
                       append (and form (tree-windows (tree-of form)))
                       append floats)))
         (by-name (pairlis names
                           (apply #'adopted-windows
                                  (mapcar #'alexandria:make-keyword names))))
         (wm (apply #'register-windows
                    (make-test-wm :outputs (loop for (connector rect) in displays
                                                 collect (list connector rect)))
                    (mapcar #'cdr by-name))))
    (loop for (connector nil form . floats) in displays
          for cell = (cell-of wm (current-context wm) connector)
          do (when form
               (edit-tree cell (constantly (tree-of (sublis by-name form)))))
             (add-floats cell (apply #'floats-in-box (windows-named floats by-name))))
    (destructuring-bind (connector . names) focus
      (focus-output-from wm connector)
      (focus-names wm connector names))
    wm))

(defun side-by-side (focus near far)
  "A TILED-DISPLAYS-WM of A, 400 by 300 with the tree of NEAR, and B, its like to the
right, with FAR. FOCUS is the window focused on A."
  (tiled-displays-wm (list "A" focus)
                     (list "A" '(0 0 400 300) near) (list "B" '(400 0 400 300) far)))

(defun add-bare-output (wm &key (x 1000) (width 1000) (height 600))
  "Connect to WM an output that no monitor has yet, WIDTH by HEIGHT at X, and answer it."
  (let ((output (proxied-output width height :x x)))
    (alexandria:appendf (wm-outputs wm) (list output))
    output))

;;; The keyboard, the displays in order of use, and what each shows and holds

(defun focus-output-from (wm connector)
  "Put the keyboard of WM's seat on the display on CONNECTOR."
  (focus-monitor (wm-seat wm) (monitor-on wm connector) wm))

(defun focus-names (wm connector names)
  "Focus the windows called NAMES, symbols, in turn in the current context's cell on
CONNECTOR of WM."
  (focus-in-order (wm-seat wm) (cell-of wm (current-context wm) connector)
                  (loop for name in names
                        collect (called wm (alexandria:make-keyword name)))
                  wm))

(defun keyboard-on (wm seat)
  "Where SEAT's keyboard is: (WINDOW CONNECTOR)."
  (multiple-value-bind (window cell) (keyboard-focus seat wm)
    (list window (and cell (monitor-connector (cell-monitor wm cell))))))

(defun keyboard-place-on (wm &optional (seat (wm-seat wm)))
  "Where SEAT's keyboard is, as (NAME CONNECTOR)."
  (destructuring-bind (window connector) (keyboard-on wm seat)
    (list (and window (window-proxy window)) connector)))

(defun is-jumped-to (wm connector context window &optional label)
  "Check that the first seat's keyboard is on WINDOW, that the display on CONNECTOR is the
focused one, and that CONTEXT, a designator, is the current one."
  (is (eq window (primary-focus wm)) "~@[~A: ~]keyboard" label)
  (is (equal connector (monitor-connector (focused-monitor wm))) "~@[~A: ~]display" label)
  (is (eq (find-context wm context) (current-context wm)) "~@[~A: ~]context" label))

(defun tiles-on (wm connector &optional (context (current-context wm)))
  "The tree of CONTEXT's cell on CONNECTOR, windows by name."
  (cell-proxy-form (cell-of wm context connector)))

(defun use-other-display (wm)
  "Reverse the order of use of WM's displays, and change nothing else."
  (setf (wm-monitors wm) (reverse (wm-monitors wm))))

(defun last-used-on (wm context connector)
  "Say that CONTEXT, a designator of one of WM's, was last used on CONNECTOR, or with NIL on
no display."
  (setf (orrery.wm::context-last-monitor (find-context wm context))
        (and connector (monitor-on wm connector))))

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

(defun output-on (wm connector)
  "The output WM's monitor on CONNECTOR is connected by."
  (monitor-output (monitor-on wm connector)))

(defun current-pad-of (wm &optional connector)
  "The current pad of the monitor of WM on CONNECTOR, or without one of the focused one."
  (monitor-current-pad (named-monitor wm connector)))

(defun pad-shown-flag-of (wm &optional connector)
  "Whether that monitor (CURRENT-PAD-OF) is marked as showing its current pad."
  (monitor-pad-shown-p (named-monitor wm connector)))

(defun summoner-of (wm &optional connector)
  "The summoner that monitor (CURRENT-PAD-OF) records, or NIL."
  (monitor-pad-summoner (named-monitor wm connector)))

(defun embed-of (wm context &optional connector)
  "An embed of the cell CELL-OF answers for WM, CONTEXT and CONNECTOR."
  (embed (context-id (if (typep context 'context) context (find-context wm context)))
         (monitor-id (named-monitor wm connector))))

(defun layout-on (wm connector)
  "The layout WM's current context has on the display on CONNECTOR: the literal of its tree,
each window by its identifier."
  (named-by-identifier (wm-windows wm)
                       (tree-form (cell-tree (cell-of wm (current-context wm) connector)))))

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

(defun leave-hosted (wm connector host)
  "Say by hand that the display on CONNECTOR of WM is not connected, and that the monitor on
HOST, or none when NIL, has its windows. Nothing is moved."
  (let ((monitor (monitor-on wm connector)))
    (setf (monitor-output monitor) nil
          (monitor-host monitor) (and host (monitor-on wm host)))))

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

(defun seat-cell-unfocused-p (wm)
  "True when WM's primary seat last took the focus in a cell that is not on the focused
monitor, as it may until it is known which display each output is (SETTLE-PRIMARY-SEAT)."
  (let* ((seat (first (wm-seats wm)))
         (cell (and seat (seat-stored-cell seat))))
    (and cell (not (eq (orrery.wm::cell-monitor wm cell) (focused-monitor wm))))))

(defun text-restarted (wm)
  "The restart file WM's state makes, without the three things a restart leaves out of it: see
DISPLACEMENT-RESTARTED; STALE-OCCURRENCE-P, for the primary seat's history; and
SEAT-CELL-UNFOCUSED-P, for its cell, which WM gives up too once each display is identified."
  (let* ((seat (first (wm-seats wm)))
         (history (and seat (seat-stored-history seat)))
         (cell (and seat (seat-stored-cell seat)))
         (displaced (loop for cell in (wm-cells wm)
                          for displacement = (cell-displacement cell)
                          when displacement collect (cons cell displacement))))
    (flet ((write-state (history cell record-of)
             (when seat
               (setf (orrery.wm::seat-%focus-history seat) history
                     (seat-stored-cell seat nil) cell))
             (loop for (cell . record) in displaced
                   do (setf (cell-displacement cell) (funcall record-of record)))))
      (unwind-protect
           (progn
             (write-state (remove-if (lambda (occurrence) (stale-occurrence-p wm occurrence))
                                     history)
                          (if (seat-cell-unfocused-p wm) nil cell)
                          (lambda (record) (displacement-restarted wm record)))
             (saved-text wm))
        (write-state history cell #'identity)))))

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
            ((and connected (not (awaited-p)) (seat-cell-unfocused-p wm))
             "the primary seat's cell is not on the focused monitor")
            ((let ((before (orrery.wm::wm-image wm)))
               (settle-monitors wm)
               (not (same-image-p before (orrery.wm::wm-image wm))))
             "a second settling changes something")
            (t (saved-fault wm))))))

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

(defun calls-about (window calls)
  "The CALLS that name WINDOW."
  (remove-if-not (lambda (call) (eq (window-proxy window) (second call))) calls))
