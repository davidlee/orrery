;;;; Property tests of displays coming and going: random runs of steps over a WM built by
;;;; hand, each step followed by a settling, as in a manage sequence, and by the publishing
;;;; that sequence ends with, whose events are checked too (FEED-FAULT). See SL-058's design
;;;; § Displays that come and go, under Tests.
;;;;
;;;; A run is made from its seed alone, so a run that fails needs none of those before it. It
;;;; is shortened to the fewest steps that still fail, and the failure prints a form that
;;;; takes those again. For a longer run, or for several processes that share one, set in the
;;;; environment of the tests:
;;;;
;;;;   ORRERY_DISPLAY_RUNS  how many runs each of the two tests makes (*DISPLAY-RUNS*)
;;;;   ORRERY_DISPLAY_SEED  the seed of the first; each next one adds 1 (by default 1)
;;;;   ORRERY_DISPLAY_STEPS how many steps a run takes (by default 12)

(in-package #:orrery/tests)

(def-suite* display-properties :in :unit)

;;; The record of homes: which displays each window belongs to, kept beside the WM and
;;; worked out from the design alone. It is plain data, and calls nothing of orrery but ONLY-IN,
;;; which takes some items out of a list:
;;;
;;;   DISPLAYS  a list of (NAME CONNECTED-P HOST), HOST a name or NIL
;;;   HOMES     a list of (LEAF CONTEXT . NAMES), NAMES those of the leaf's homes there
;;;   CELL      (CONTEXT . NAME)

(defun stands-on (displays name)
  "The display whose cells show what belongs to NAME: itself while it is connected or has no
host, else what its host stands on."
  (destructuring-bind (connected-p host) (rest (assoc name displays :test #'equal))
    (if (or connected-p (null host)) name (stands-on displays host))))

(defun settled-hosts (displays order waiting-p)
  "DISPLAYS once settled, ORDER their names, used last first. A connected one has no host; one
that is neither connected nor hosted gets the connected one used last, unless an output
still waits for its identity (WAITING-P)."
  (let ((host (find-if (lambda (name) (second (assoc name displays :test #'equal))) order)))
    (loop for (name connected-p its-host) in displays
          collect (list name connected-p
                        (unless connected-p
                          (or its-host (unless waiting-p host)))))))

(defun homes-in (homes leaf context)
  "The displays LEAF belongs to in CONTEXT."
  (cddr (find-if (lambda (entry) (and (equal leaf (first entry)) (equal context (second entry))))
                 homes)))

(defun with-homes (homes leaf context names)
  "HOMES with NAMES for those of LEAF in CONTEXT; with none, it belongs to no cell there."
  (let ((others (remove-if (lambda (entry)
                             (and (equal leaf (first entry)) (equal context (second entry))))
                           homes)))
    (if names (acons leaf (cons context names) others) others)))

(defun homes-at (homes displays leaf cell)
  "The homes of LEAF that stand on CELL's display, so that CELL holds it when there is any."
  (remove-if-not (lambda (name) (equal (cdr cell) (stands-on displays name)))
                 (homes-in homes leaf (car cell))))

(defun homes-once-sent (homes displays leaf from to &key alone-p)
  "HOMES once LEAF went from the cell FROM to the cell TO: the homes that stand on the display
it left go, and TO's is added unless TO holds it already. ALONE-P is for a pin or a pad, where
it then leaves each other cell."
  (let* ((homes (with-homes homes leaf (car from)
                  (only-in (homes-in homes leaf (car from))
                           (homes-at homes displays leaf from))))
         (there (homes-at homes displays leaf to))
         (others (unless alone-p (homes-in homes leaf (car to)))))
    (with-homes homes leaf (car to)
      (if there (union there others :test #'equal) (cons (cdr to) others)))))

(defun homes-once-summoned (homes pad name)
  "HOMES once the travelling PAD was summoned on the display NAME: that is the one home of all
it holds."
  (loop for entry in homes
        collect (if (equal pad (second entry)) (list (first entry) pad name) entry)))

(defun homes-once-closed (homes leaf)
  "HOMES once the window LEAF closed."
  (remove leaf homes :key #'first :test #'equal))

(defun expected-places (homes displays)
  "Where the leaves are by the record: a list of (LEAF CONTEXT NAME), one for each cell that
holds one."
  (loop for (leaf context . names) in homes
        append (loop for name in (remove-duplicates
                                  (mapcar (lambda (name) (stands-on displays name)) names)
                                  :test #'equal)
                     collect (list leaf context name))))

(test the-record-of-homes-gives-the-worked-table
  (let ((homes '(("w" "x" "A") ("s" "x" "A" "B") ("t" "x" "A" "C"))))
    (labels ((plugged (displays names)
               (loop for (name nil host) in displays
                     collect (list name (member name names :test #'equal) host)))
             (rows (displays rows)
               ;; a row: the displays connected, and what each cell holds and owes it to
               (loop for (connected on-a on-b on-c) in rows
                     do (setf displays (settled-hosts (plugged displays connected)
                                                      '("A" "B" "C") nil))
                        (loop for name in '("A" "B" "C")
                              for cell in (list on-a on-b on-c)
                              do (is (equal cell (held displays name))
                                     "with ~A connected, on ~A" connected name)))
               displays)
             (held (displays name)
               (loop for (leaf) in homes
                     for owed = (homes-at homes displays leaf (cons "x" name))
                     when owed collect (cons leaf (sort (copy-list owed) #'string<)))))
      (let* ((at-first '(("A" "B" "C") (("w" "A") ("s" "A") ("t" "A")) (("s" "B")) (("t" "C"))))
             (a-away '(("B" "C") () (("w" "A") ("s" "A" "B") ("t" "A")) (("t" "C"))))
             (both-away (rows '(("A" t nil) ("B" t nil) ("C" t nil))
                              (list at-first
                                    a-away
                                    '(("C") () () (("w" "A") ("s" "A" "B") ("t" "A" "C")))))))
        (rows both-away (list a-away at-first))
        (rows both-away (list '(("A" "C") (("w" "A") ("s" "A") ("t" "A")) ()
                                (("s" "B") ("t" "C")))
                              at-first))))))

;;; The record of marks: what each leaf has of them in each cell, kept beside the WM from
;;; what was done to it, and never read from it after a settling (NOTE-LAYOUT). An entry is
;;; (KEY . FACTS): KEY is (LEAF CONTEXT NAME), its cell's, and FACTS (FULLSCREEN MAXIMIZED
;;; MINIMISED-P . SHADES): its two zoom marks, whether it is marked minimised itself, and a
;;; token for each minimised container that holds it there.

(defun out-of-view-p (facts)
  "True when FACTS say that the leaf is minimised, itself or with a container."
  (and (or (third facts) (nthcdr 3 facts)) t))

(defun marks-once-displaced (shown name host tag)
  "SHOWN, the entries of all cells, once what the display NAME has went to HOST; second the
entries NAME had. A leaf HOST has already keeps the marks it has there. The containers that
enter are others, so TAG, used once, is added to their tokens."
  (flet ((of-name-p (entry) (equal name (third (first entry)))))
    (let ((saved (remove-if-not #'of-name-p shown))
          (others (remove-if #'of-name-p shown)))
      (values (append others
                      (loop for ((leaf context) fullscreen maximized minimised-p . shades)
                              in saved
                            for key = (list leaf context host)
                            unless (assoc key others :test #'equal)
                              collect (list* key fullscreen maximized minimised-p
                                             (mapcar (lambda (shade) (cons tag shade)) shades))))
              saved))))

(defun marks-once-returned (shown saved host owed-p stays-p)
  "SHOWN once a display took back from HOST each leaf OWED-P accepts, of SAVED, the entries it
had when it went; OWED-P and STAYS-P are functions of a KEY. One that STAYS-P accepts is on
HOST too, and returns with the marks it had. Any other leaves HOST, with the zoom marks it
has there, and in view when it is in view there: each container that hides it at home is
opened. Out of view there, it is so at home, by itself where no container does it."
  (flet ((there (key)
           (assoc (list (first key) (second key) host) shown :test #'equal)))
    (let* ((back (remove-if-not owed-p saved :key #'car))
           (going (remove-if stays-p back :key #'car))
           (opened (loop for (key . facts) in going
                         unless (out-of-view-p (rest (there key)))
                           append (nthcdr 3 facts))))
      (append (only-in shown (loop for (key) in going collect (there key)))
              (loop for entry in back
                    for (key fullscreen maximized minimised-p . its-shades) = entry
                    for shades = (only-in its-shades opened)
                    for now = (rest (there key))
                    collect (cond ((not (member entry going))
                                   (unless (equal (rest entry) now)
                                     (note-reached :returns-with-marks-of-its-own))
                                   (list* key fullscreen maximized minimised-p shades))
                                  (t
                                   (note-home-coming (rest entry) now shades)
                                   (list* key (first now) (second now)
                                          (if shades minimised-p (out-of-view-p now))
                                          shades))))))))

(defun note-home-coming (saved now shades)
  "Note what is special about a leaf that had SAVED when its display went, has NOW on the host,
and is hidden at home by the containers of SHADES."
  (loop for event in '(:home-in-another-zoom :home-minimised :home-in-view
                       :home-in-a-minimised-container)
        for reached-p in (list (not (equal (subseq saved 0 2) (subseq now 0 2)))
                               (and (out-of-view-p now) (not (out-of-view-p saved)))
                               (and (out-of-view-p saved) (not (out-of-view-p now)))
                               shades)
        when reached-p do (note-reached event)))

(defun zooms-toggled (zoom fullscreen maximized)
  "The zoom marks FULLSCREEN and MAXIMIZED, as a list, once the user toggled ZOOM for a window
whose client asks for neither. To maximise a fullscreen window ends its fullscreen."
  (let ((fullscreen-p (eq fullscreen :on)))
    (if (eq zoom :fullscreen)
        (list (if fullscreen-p :off :on) maximized)
        (list (if fullscreen-p :off fullscreen)
              (if (and (eq maximized :on) (not fullscreen-p)) :off :on)))))

(test the-record-of-marks-has-the-newer-act-win-for-what-leaves-the-host
  ;; "b" and "c" are in a minimised container of A, and "s" is on B too
  (multiple-value-bind (shown saved)
      (marks-once-displaced '((("a" "x" "A") nil nil nil) (("b" "x" "A") nil nil nil "1")
                              (("c" "x" "A") nil nil t "1") (("s" "x" "A") :on nil nil)
                              (("s" "x" "B") nil nil t))
                            "A" "B" 7)
    (flet ((returned (shown)
             (marks-once-returned shown saved "B" (constantly t)
                                  (lambda (key) (equal "s" (first key)))))
           (is-entries (expected entries)
             (is (null (set-exclusive-or expected entries :test #'equal)) "~S" entries)))
      (is-entries '((("s" "x" "B") nil nil t) (("a" "x" "B") nil nil nil)
                    (("b" "x" "B") nil nil nil (7 . "1")) (("c" "x" "B") nil nil t (7 . "1")))
                  shown)
      (is-entries (cons '(("s" "x" "B") nil nil t) saved) (returned shown))
      (is-entries '((("s" "x" "B") nil nil t) (("s" "x" "A") :on nil nil)
                    (("a" "x" "A") :on nil t) (("b" "x" "A") nil nil nil)
                    (("c" "x" "A") nil nil t))
                  (returned '((("s" "x" "B") nil nil t) (("a" "x" "B") :on nil nil (7 . "2"))
                              (("b" "x" "B") nil nil nil) (("c" "x" "B") nil nil t)))))))

;;; The desk of a run: a WM, and the record beside it

(defstruct (desk (:constructor make-desk (wm displays)))
  "A WM under test and the record of homes and marks of its windows. A display is named by its
connector, a context by its id, and a window by river's identifier, which a restart keeps."
  wm
  displays       ; as SETTLED-HOSTS answers them: every display a run may plug in
  (homes '())
  (marks '())    ; the record of marks: what each cell has,
  (saved '())    ; and (NAME . ENTRIES), what the display NAME had when it went
  (waiting '())  ; the displays announced and of no monitor yet,
  (parked '())   ; and those of them identified: new, they may take over one not identified yet
  (held-away '()) ; the displays that held a context when they were unplugged
  (fault nil)    ; what a step found wrong in what it did
  (said '())     ; (SNAPSHOT . EVENT), the snapshot event made last, for SNAPSHOT-SAID
  (opened 0)     ; how many windows were made
  (tags 0))      ; how many displays went

(defparameter *display-names* '("DP-1" "DP-2" "DP-3" "DP-4")
  "The displays a run may plug in.")

(defun display-area (name)
  "The rect of the display NAME: they stand side by side."
  (list (* 100 (position name *display-names* :test #'equal)) 0 100 100))

(defvar *reached* '()
  "What the runs of a test have come across.")

(defun note-reached (event)
  (pushnew event *reached*))

(defun leaf-name (leaf)
  "What the record calls LEAF."
  (if (embed-p leaf)
      (list :embed (embed-context-id leaf) (embed-monitor-id leaf))
      (window-identifier leaf)))

(defun cell-name (desk cell)
  "What the record calls CELL of DESK's WM."
  (cons (context-id (cell-context (desk-wm desk) cell))
        (monitor-connector (orrery.wm::cell-monitor (desk-wm desk) cell))))

(defun places (wm)
  "Where the leaves of WM are, as EXPECTED-PLACES says where they should be."
  (loop for context in (all-contexts wm)
        append (loop for (monitor . cell) in (orrery.wm::context-cells context)
                     append (loop for leaf in (leaves-of cell)
                                  collect (list (leaf-name leaf) (context-id context)
                                                (monitor-connector monitor))))))

(defun marks-of-cells (wm)
  "The entries of a record of marks that the cells of WM make now."
  (labels ((entries (child shades place)
             (let* ((item (child-item child))
                    (marks (child-marks child))
                    (minimised-p (eq :on (getf marks :minimised))))
               (if (container-p item)
                   (loop with shades = (if minimised-p (cons (container-id item) shades) shades)
                         for child in (container-children item)
                         append (entries child shades place))
                   (list (list* (cons (leaf-name item) place)
                                (getf marks :fullscreen) (getf marks :maximized)
                                minimised-p shades))))))
    (loop for context in (all-contexts wm)
          append (loop for (monitor . cell) in (orrery.wm::context-cells context)
                       for place = (list (context-id context) (monitor-connector monitor))
                       append (loop for child in (append (container-children (cell-tree cell))
                                                         (cell-floating cell))
                                    append (entries child '() place))))))

(defun marks-in-sight (entries)
  "What ENTRIES of a record of marks say that can be seen: each KEY, the two zoom marks, and
whether the leaf is out of view."
  (loop for (key . facts) in entries
        collect (list key (first facts) (second facts) (out-of-view-p facts))))

(defun connected-names (desk)
  "The displays of DESK that are connected."
  (loop for (name connected-p) in (desk-displays desk) when connected-p collect name))

(defun absent-names (desk)
  "The displays of DESK that are not plugged in."
  (only-in *display-names* (append (connected-names desk) (desk-waiting desk))))

(defun stays (desk)
  "A list (HOST . HOMES) for each home of a leaf of DESK that stands on another display, HOST:
HOMES are all it has in that context."
  (loop for (nil nil . homes) in (desk-homes desk)
        append (loop for home in homes
                     for host = (stands-on (desk-displays desk) home)
                     unless (equal home host) collect (cons host homes))))

(defun note-guest (desk window cell-name event)
  "Note EVENT when the cell of CELL-NAME in DESK has WINDOW for another display."
  (when (remove (cdr cell-name)
                (homes-at (desk-homes desk) (desk-displays desk) (leaf-name window) cell-name)
                :test #'equal)
    (note-reached event)))

;;; What the steps do to the record

(defun send-recorded (desk windows from to send)
  "Call SEND, which sends WINDOWS of DESK from the cell FROM to the cell TO and answers false
when it is refused; then record it. A context can go with its last window, so the cells are
named before."
  (let ((from-name (cell-name desk from))
        (to-name (cell-name desk to))
        (alone-p (overlay-context-p (cell-context (desk-wm desk) to))))
    (when (and (funcall send) (not (eq from to)))
      (dolist (window windows)
        (note-guest desk window from-name :guest-sent-away)
        (note-guest desk window to-name :sent-to-where-it-is-a-guest)
        (setf (desk-homes desk)
              (homes-once-sent (desk-homes desk) (desk-displays desk) (leaf-name window)
                               from-name to-name :alone-p alone-p))))))

(defun record-connection (desk names connected-p)
  "The displays NAMES of DESK are connected, or not, and none of them waits."
  (setf (desk-waiting desk) (only-in (desk-waiting desk) names)
        (desk-parked desk) (only-in (desk-parked desk) names)
        (desk-displays desk) (loop for (name was-p host) in (desk-displays desk)
                                   collect (list name
                                                 (if (member name names :test #'equal)
                                                     connected-p
                                                     was-p)
                                                 host))))

(defun note-returns (desk names)
  "Note in which order the displays NAMES of DESK, now back, return."
  (let ((hosted (remove nil (desk-displays desk) :key #'third)))
    (when (rest (intersection names (mapcar #'first hosted) :test #'equal))
      (note-reached :two-return-in-one-step))
    (loop for (name connected-p host) in hosted
          do (cond ((not connected-p)
                    (when (member host names :test #'equal)
                      (note-reached :returns-before-its-guest)))
                   ((not (member host (connected-names desk) :test #'equal))
                    (note-reached :returns-before-its-host))))))

(defun note-held-returns (desk names)
  "Note that a display of NAMES, now back, held a context when it was unplugged."
  (when (intersection names (desk-held-away desk) :test #'equal)
    (note-reached :a-held-display-returned)
    (setf (desk-held-away desk) (only-in (desk-held-away desk) names))))

(defun change-marks (desk cell leaves function)
  "Replace the FACTS of each of LEAVES in CELL of DESK's WM by FUNCTION of them."
  (destructuring-bind (context . name) (cell-name desk cell)
    (let ((keys (loop for leaf in leaves collect (list (leaf-name leaf) context name))))
      (setf (desk-marks desk)
            (loop for entry in (desk-marks desk)
                  collect (if (member (first entry) keys :test #'equal)
                              (cons (first entry) (apply function (rest entry)))
                              entry))))))

(defun settle-marks (desk settled order)
  "Do to the record of marks of DESK what a settling does that makes its displays SETTLED, ORDER
their names, used last first: each connected again takes back what it had, then each that
went gives what it has to its host."
  (let ((hosts (loop for (name nil host) in (desk-displays desk) collect (list name nil host))))
    (dolist (name order)
      (destructuring-bind (connected-p host) (rest (assoc name (desk-displays desk) :test #'equal))
        (when (and connected-p host)
          ;; by the hosts alone: another that returns too has not taken its own back yet
          (let ((stand (stands-on hosts name)))
            (setf (third (assoc name hosts :test #'equal)) nil)
            (flet ((stands-there (there)
                     (lambda (key)
                       (homes-at (desk-homes desk) hosts (first key) (cons (second key) there)))))
              (setf (desk-marks desk)
                    (marks-once-returned (desk-marks desk)
                                         (rest (assoc name (desk-saved desk) :test #'equal))
                                         stand (stands-there name) (stands-there stand))))))))
    (dolist (name order)
      (let ((host (third (assoc name settled :test #'equal))))
        (when (and host (null (third (assoc name hosts :test #'equal))))
          (multiple-value-bind (marks saved)
              (marks-once-displaced (desk-marks desk) name host (incf (desk-tags desk)))
            (setf (desk-marks desk) marks)
            (push (cons name saved) (desk-saved desk))))))))

;;; A display that is new

(defun record-takeover (desk old new)
  "The display NEW of DESK has taken over OLD: all that names OLD names NEW, and OLD is a
display that is not connected."
  (flet ((renamed (form)
           (subst new old form :test #'equal)))
    (setf (desk-homes desk) (renamed (desk-homes desk))
          (desk-marks desk) (renamed (desk-marks desk))
          (desk-saved desk) (renamed (desk-saved desk))
          (desk-displays desk)
          (loop for (name connected-p host) in (desk-displays desk)
                collect (cond ((equal name new) (list name t nil))
                              ((equal name old) (list name nil nil))
                              (t (list name connected-p (renamed host))))))))

(defun record-new-displays (desk known)
  "Do to the record of DESK what matching does with the identified displays that are not in
KNOWN, the names the WM's monitors had, used last first. With a known one connected each is
new. With none, while an output has not said which it is, they wait; else the first by name
takes over the one used last of those with no host. Answers KNOWN, the name taken over
replaced."
  (let ((new (sort (union (only-in (connected-names desk) known) (desk-parked desk)
                          :test #'equal)
                   #'string<))
        (unidentified (only-in (desk-waiting desk) (desk-parked desk))))
    (cond ((null new) known)
          ((intersection (connected-names desk) known :test #'equal)
           (note-reached :new-beside-another)
           (record-connection desk new t)
           known)
          (unidentified
           (note-reached :waits-to-take-over)
           (record-connection desk new nil)
           (setf (desk-waiting desk) (append (desk-waiting desk) new)
                 (desk-parked desk) new)
           known)
          (t
           (let ((old (find-if-not (lambda (name)
                                     (third (assoc name (desk-displays desk) :test #'equal)))
                                   known)))
             (note-reached :taken-over)
             (record-connection desk new t)
             (record-takeover desk old (first new))
             (substitute (first new) old known :test #'equal))))))

;;; The commands that name a display, and MOVE from one display to the next

(defun select-at (desk window level run-p)
  "Give the keyboard to WINDOW, which can take it, and make the selection the item LEVEL
containers up from it, never the root of the tiles, and with RUN-P its next sibling too.
Answers the windows so selected and the cell that stores them."
  (let* ((wm (desk-wm desk))
         (seat (wm-seat wm)))
    (user-focus seat window wm)
    (let* ((cell (nth-value 1 (keyboard-focus seat wm)))
           (holder (holding-cell cell window wm))
           (tree (orrery.wm::cell-holding-tree cell window wm))
           (item (nth-modulo (remove (cell-tree holder) (lineage tree window)) level))
           (next (and run-p (second (member item (orrery.model::sibling-items tree item))))))
      (setf (seat-selection seat)
            (selection-of item tree window (orrery.wm::seat-stored-history seat)
                          (or next item)))
      (values (append (item-windows item) (and next (item-windows next))) holder))))

(defun keyboard-display (desk)
  "The connector of the display the keyboard of DESK's WM is on."
  (monitor-connector (focused-monitor (desk-wm desk))))

(defun named-display (desk designator)
  "The connected display of DESK that DESIGNATOR names, reckoned from the one the keyboard
is on, or NIL. The displays stand side by side in the order of *DISPLAY-NAMES*."
  (let* ((names (connected-names desk))
         (row (remove-if-not (lambda (name) (member name names :test #'equal)) *display-names*))
         (here (position (keyboard-display desk) row :test #'equal)))
    (flet ((at (step) (and here (nth (+ here step) row))))
      (case designator
        (:next (and here (or (at 1) (first row))))
        (:previous (and here (if (plusp here) (at -1) (car (last row)))))
        (:left (and here (plusp here) (at -1)))
        (:right (at 1))
        ((:up :down :top :bottom) nil)
        (t (find designator row :test #'equal))))))

(defun send-by-command (desk command designator window level run-p)
  "Call COMMAND, which sends the selection to the display DESIGNATOR names, on the
selection SELECT-AT makes, and record where that takes it."
  (multiple-value-bind (windows from) (select-at desk window level run-p)
    (let* ((wm (desk-wm desk))
           (name (named-display desk designator))
           (pinned (pinned-context wm)))
      (flet ((sent-p () (not (warnings-from (lambda () (funcall command designator))))))
        (if (and name (not (equal name (keyboard-display desk))))
            (send-recorded
             desk windows from (if (eq (cell-context wm from) pinned)
                                   (context-cell pinned (monitor-on wm name))
                                   (presented-cell wm (monitor-on wm name)))
             (lambda ()
               (when (sent-p)
                 (note-reached :sent-by-command))))
            (sent-p))))))

;; One move seldom reaches the edge of a display, so a step makes a few.
(defun move-across (desk side window level run-p)
  "Move the selection SELECT-AT makes towards SIDE, until it goes to the next display or
four times. Only going there changes a home, and it takes the keyboard with it. Nothing
for a selection in an embed, or with no display connected, where MOVE of a float fails
for want of an area (a fault older than the displays)."
  (unless (connected-names desk)
    (return-from move-across))
  (multiple-value-bind (windows from) (select-at desk window level run-p)
    (let* ((wm (desk-wm desk))
           (here (keyboard-display desk))
           (name (named-display desk side)))
      (labels ((gone-p () (not (equal here (keyboard-display desk))))
               (move-there ()
                 (loop repeat 4
                       do (orrery.commands::move side)
                       until (gone-p))
                 (when (gone-p)
                   (note-reached :moved-across))))
        (when (eq from (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
          (if name
              (send-recorded desk windows from (presented-cell wm (monitor-on wm name))
                             (lambda () (move-there) (gone-p)))
              (move-there)))))))

;;; Holds, and a jump behind one. Neither changes a home but :BRING's, so the steps check
;;; for themselves what they do to what is shown.

(defun holds (wm)
  "A list (NAME . CONTEXT) for each display of WM that holds a context, CONTEXT its id."
  (loop for monitor in (wm-monitors wm)
        for held = (monitor-held-context monitor)
        when held collect (cons (monitor-connector monitor) (context-id held))))

(defun held-elsewhere-p (monitor context)
  "True when MONITOR holds another context than CONTEXT."
  (not (member (monitor-held-context monitor) (list nil context))))

(defun behind-hold-p (wm cell)
  "True when the display of CELL holds another context than CELL's."
  (held-elsewhere-p (orrery.wm::cell-monitor wm cell) (cell-context wm cell)))

(defun check-step (desk holds-p what)
  "Have DESK's step found wrong, WHAT saying how, unless HOLDS-P."
  (unless (or holds-p (desk-fault desk))
    (setf (desk-fault desk) what)))

(defun check-holds (desk expected)
  "Have DESK's step found wrong unless its holds are EXPECTED, as HOLDS answers them."
  (check-step desk (null (set-exclusive-or (holds (desk-wm desk)) expected :test #'equal))
              (format nil "the holds are ~S, not ~S" (holds (desk-wm desk)) expected)))

(defun check-shown (desk cell)
  "Have DESK's step found wrong unless CELL is the one presented on its display."
  (check-step desk (eq cell (presented-cell (desk-wm desk)
                                            (orrery.wm::cell-monitor (desk-wm desk) cell)))
              (format nil "~S is not shown" (cell-name desk cell))))

(defun check-keyboard (desk)
  "Have DESK's step found wrong unless the keyboard is in a cell on display."
  (let ((wm (desk-wm desk)))
    (check-step desk (member (nth-value 1 (keyboard-focus (wm-seat wm) wm))
                             (orrery.wm::shown-cells wm))
                "the keyboard is in a cell that is not on display")))

(defun toggle-hold-recorded (desk)
  "Call TOGGLE-HOLD on the focused display of DESK. A hold set leaves in sight what was; one
released shows the shared context, which stays the one it was."
  (let* ((wm (desk-wm desk))
         (monitor (focused-monitor wm))
         (name (monitor-connector monitor))
         (held-p (monitor-held-context monitor))
         (shared (shared-context wm))
         (shown (presented-cell wm monitor))
         (others (remove name (holds wm) :key #'car :test #'equal)))
    (toggle-hold)
    (note-reached (if held-p :a-hold-released :a-hold-set))
    (check-holds desk (if held-p
                          others
                          (acons name (car (cell-name desk shown)) others)))
    (check-step desk (eq shared (shared-context wm)) "the shared context changed")
    (check-shown desk (if held-p (context-cell shared monitor) shown))
    (check-keyboard desk)))

(defun jump-recorded (desk window from behaviour)
  "Jump to WINDOW in the context of the cell FROM, which holds it, with *JUMP-BEHIND-HOLD*
BEHAVIOUR, and record what that does. The WM is asked which cell the jump is for, and for
:BRING where it lands. A refused jump changes nothing; one that goes through shows the cell
the window is then in."
  (let* ((wm (desk-wm desk))
         (context (cell-context wm from))
         (cell (orrery.wm::cell-with-window wm context window))
         (monitor (orrery.wm::cell-monitor wm cell))
         (behind-p (behind-hold-p wm cell))
         (landing (and behind-p (eq behaviour :bring)
                       (orrery.wm::landing-monitor context monitor wm)))
         (bring-p (and landing (monitor-output landing)
                       (not (held-elsewhere-p landing context))))
         (to (if bring-p (context-cell context landing) cell))
         (released-p (and behind-p (eq behaviour :release)))
         (unshared-p (not (eq context (shared-context wm))))
         (holds (if released-p
                    (remove (monitor-connector monitor) (holds wm) :key #'car :test #'equal)
                    (holds wm)))
         (before (orrery.wm::state-snapshot wm))
         (refused-p nil))
    (flet ((jump ()
             (let ((*jump-behind-hold* behaviour))
               (setf refused-p (and (warnings-from (lambda () (focus-window window context))) t)))
             (not refused-p)))
      (if bring-p
          (send-recorded desk (list window) cell to #'jump)
          (jump)))
    (when behind-p
      (check-step desk (eq refused-p (not (or released-p bring-p)))
                  (format nil "the jump was ~:[not ~;~]refused" refused-p)))
    (cond (refused-p
           (when behind-p
             (note-reached :a-jump-refused))
           (check-step desk (equalp before (orrery.wm::state-snapshot wm))
                       "a refused jump changed something"))
          (t
           (cond ((and released-p unshared-p) (note-reached :released-to-another-context))
                 (bring-p (note-reached :brought-by-a-jump)))
           (check-holds desk holds)
           (check-keyboard desk)
           (when (monitor-output (orrery.wm::cell-monitor wm to))
             (check-shown desk to))))))

;;; What a step may take. Each raw integer of a step is resolved, modulo how many there are,
;;; among the values of its kind when the step is taken.

(defun subsets (items)
  "Every list of some of ITEMS, in their order, the empty one last."
  (if items
      (let ((others (subsets (rest items))))
        (append (mapcar (lambda (other) (cons (first items) other)) others) others))
      '(())))

(defun items-in (cell)
  "The windows of CELL, and the containers in it that can be moved whole."
  (append (cell-windows cell)
          (rest (orrery.model::tree-containers (cell-tree cell)))
          (remove-if-not #'container-p (mapcar #'child-item (cell-floating cell)))))

(defun restorable-in (wm cell)
  "The minimised windows of CELL that RESTORE-ITEM opens: not one in a container that CELL does
not show as one, since all it has beside the window is an embed with nothing to show. Its mark
stays (a fault with one display too)."
  (flet ((containers-above (forest window)
           (mapcar #'container-id
                   (rest (lineage (holding-tree (car forest) (cdr forest) window) window)))))
    (remove-if-not (lambda (window)
                     (subsetp (containers-above (orrery.wm::cell-forest cell) window)
                              (containers-above (orrery.wm::shown-forest wm cell) window)
                              :test #'equal))
                   (cell-suppressed-windows cell))))

(defun step-choices (desk kind)
  "The values a raw integer of KIND may stand for in DESK now."
  (let ((wm (desk-wm desk)))
    (flet ((places-of (items-of)
             (loop for cell in (wm-cells wm)
                   append (loop for item in (funcall items-of cell) collect (cons item cell)))))
      (ecase kind
        (:window (wm-windows wm))
        (:place (places-of #'cell-windows)) ; (WINDOW . CELL)
        (:item (places-of #'items-in))      ; (WINDOW-OR-CONTAINER . CELL)
        (:held-twice                        ; (WINDOW FROM TO), two cells of one context
         (loop for context in (all-contexts wm)
               append (loop for from in (cells-of context)
                            append (loop for to in (remove from (cells-of context))
                                         append (loop for window in (cell-windows from)
                                                      when (cell-holds-window-p to window)
                                                        collect (list window from to))))))
        (:out-of-view (places-of (lambda (cell) (restorable-in wm cell)))) ; (WINDOW . CELL)
        (:jumpable                          ; (WINDOW . CELL), of a context of the sequence
         (let* ((places (remove-if (lambda (place)
                                     (overlay-context-p (cell-context wm (cdr place))))
                                   (places-of #'cell-windows)))
                (behind (remove-if-not (lambda (place) (behind-hold-p wm (cdr place))) places))
                (unshared (remove (shared-context wm) behind
                                  :key (lambda (place) (cell-context wm (cdr place))))))
           ;; the few behind a hold are there several times, most those of a context that
           ;; no release shows of itself
           (append places
                   (loop repeat 3 append behind)
                   (loop repeat 12 append unshared))))
        (:behaviour '(:release :bring :bring :refuse))
        (:focusable (remove-if-not (lambda (window) (orrery.wm::focusable-cell window wm))
                                   (wm-windows wm)))
        (:level '(0 1 2))
        (:run '(nil nil t))
        (:designator (append '(:next :previous :left :right :up :down) *display-names*))
        (:zoom '(:fullscreen :maximized))
        (:side '(:left :right :top :bottom))
        ;; the displays stand side by side, so most go where there can be one
        (:sideways-first '(:left :right :left :right :top :bottom))
        (:alteration '(:position :description))
        (:context (context-sequence wm))
        (:overlay (orrery.wm::wm-overlays wm))
        (:pad (wm-pads wm))
        (:connected (connected-names desk))
        (:absent (absent-names desk))
        ;; one or more displays
        (:some-plugged (butlast (subsets (append (connected-names desk) (desk-waiting desk)))))
        (:some-absent (butlast (subsets (absent-names desk))))
        (:some-waiting (butlast (subsets (desk-waiting desk))))
        (:any-displays (subsets *display-names*))))))

;;; The steps

(defun new-window (desk)
  "A window river announced to DESK's WM and orrery has not adopted."
  (let* ((wm (desk-wm desk))
         (window (identified-window (funcall (orrery.wm::wm-minter wm)) :adopted-p nil
                                    :identifier (format nil "w~D" (incf (desk-opened desk))))))
    (alexandria:appendf (wm-windows wm) (list window))
    window))

(defun travels-p (pad)
  "True when the pad PAD of a run travels."
  (equal "app" (context-name pad)))

(defun overlay-cell (wm overlay)
  "The cell of OVERLAY, a pad or the pins, that a window sent there enters."
  (if (and (pad-context-p wm overlay) (travels-p overlay))
      (context-cell overlay (pad-monitor overlay wm))
      (landing-cell wm overlay)))

(defun send-item (desk item from to)
  "Send ITEM, a window or a container of the cell FROM, to the cell TO."
  (let* ((wm (desk-wm desk))
         (seat (wm-seat wm)))
    (send-recorded
     desk (item-windows item) from to
     (lambda ()
       (cond ((not (container-p item)) (move-window-to-cell wm seat item to from))
             ((not (cell-tile-p from item)) (move-float-to-cell wm seat item to from))
             ;; its answer is no refusal when TO holds them all
             ((not (orrery.wm::overlay-cell-p wm to))
              (move-items-to-cell wm seat (list item) to from)
              t))))))

(defun restart-desk (desk identified announced)
  "Save DESK's WM and go on with the one a restart makes of it, where the displays IDENTIFIED
are known at once, and those ANNOUNCED say only later which they are."
  (when (some #'third (desk-displays desk))
    (note-reached :restart-with-a-display-away))
  (when (find-if-not #'monitor-output (remove nil (wm-monitors (desk-wm desk))
                                              :key #'monitor-held-context))
    (note-reached :saved-with-a-hold-away))
  (setf (desk-wm desk)
        (restored-as-saved (round-trip (orrery.wm::state-snapshot (desk-wm desk)))))
  (record-connection desk *display-names* nil)
  (plug-in desk identified)
  (announce-displays desk (only-in announced identified)))

(defun announce-displays (desk names)
  "Plug the displays NAMES into DESK's WM, none of which says yet which it is."
  (dolist (name names)
    (announce (desk-wm desk) name :rect (display-area name))
    (push name (desk-waiting desk))))

(defun identify-displays (desk names)
  "Have the waiting displays NAMES of DESK say which they are."
  (identify-outputs (desk-wm desk) names)
  (record-connection desk names t)
  (note-returns desk names)
  (note-held-returns desk names))

(defun plug-in (desk names)
  "Connect the displays NAMES to DESK's WM."
  (announce-displays desk names)
  (identify-displays desk names))

(defun alter-display (desk name what)
  "Change one thing of the connected display NAME of DESK, as WHAT says: its :POSITION, by a
little downwards, so that it stays beside the others, or its :DESCRIPTION, if it has one,
by the connector that may end it, which leaves it the same display. river's new description
reaches the monitor only with another output, so the display goes and comes back before the
WM settles."
  (let* ((wm (desk-wm desk))
         (output (output-of-display wm name))
         (description (monitor-description (monitor-on wm name))))
    (ecase what
      (:position
       (note-reached :an-output-moved)
       (setf (orrery.wm::output-y output) (mod (+ (orrery.wm::output-y output) 10) 30)))
      (:description
       (when description
         (note-reached :a-display-described-anew)
         (remove-outputs wm (list name))
         (announce wm name :description (if (equal description name)
                                            (format nil "~A (~:*~A)" name)
                                            name))
         (identify-outputs wm (list name)))))))

(defmacro display-step (name weight (desk &rest arguments) &body body)
  "An entry of *DISPLAY-STEPS*: the step NAME, drawn WEIGHT times as often as one of weight 1.
BODY does it to DESK's WM and then to its record, with each of ARGUMENTS, (VARIABLE KIND),
bound to one of its STEP-CHOICES; a step one of whose kinds has none does nothing."
  `(list ,name ,weight ',(mapcar #'second arguments)
         (lambda (,desk ,@(mapcar #'first arguments))
           (declare (ignorable ,desk))
           ,@body)))

(defparameter *display-steps*
  (list
   ;; How a run begins, and how one without edits ends: never drawn.
   (display-step :nothing 0 (desk))
   (display-step :connect-all 0 (desk)
     (identify-displays desk (desk-waiting desk))
     (plug-in desk (absent-names desk)))
   ;; Displays. These alone are the steps of a run without edits (*COMING-AND-GOING*).
   (display-step :unplug 5 (desk (names :some-plugged))
     (when (intersection names (mapcar #'first (stays desk)) :test #'equal)
       (note-reached :a-host-with-guests-goes))
     (let ((held (intersection names (mapcar #'car (holds (desk-wm desk))) :test #'equal)))
       (when held
         (note-reached :a-held-display-unplugged)
         (setf (desk-held-away desk) (union held (desk-held-away desk) :test #'equal))))
     (remove-outputs (desk-wm desk) names)
     (record-connection desk names nil)
     (unless (connected-names desk)
       (note-reached :all-displays-gone)))
   (display-step :plug 6 (desk (names :some-absent))
     (plug-in desk names))
   (display-step :announce 1 (desk (name :absent))
     (announce-displays desk (list name)))
   (display-step :identify 3 (desk (names :some-waiting))
     (note-reached :an-identity-comes-late)
     (identify-displays desk names))
   (display-step :restart 2 (desk (identified :any-displays) (announced :any-displays))
     (restart-desk desk identified announced))
   (display-step :alter 1 (desk (name :connected) (what :alteration))
     (alter-display desk name what))
   ;; Windows. What opens or is sent without naming a display goes where the WM says.
   (display-step :open 3 (desk)
     (let* ((wm (desk-wm desk))
            (seat (wm-seat wm))
            (arrival (arrival-cell wm seat))
            (cell (holding-cell arrival (seat-focus seat arrival wm) wm))
            (window (new-window desk)))
       (orrery.wm::adopt-new-windows wm)
       (destructuring-bind (context . name) (cell-name desk cell)
         (setf (desk-homes desk)
               (with-homes (desk-homes desk) (leaf-name window) context (list name))))))
   (display-step :close 2 (desk (window :window))
     (dolist (cell (orrery.wm::window-cells (desk-wm desk) window))
       (note-guest desk window (cell-name desk cell) :guest-closed))
     (setf (window-closed-p window) t)
     (orrery.wm::reap-closed-windows (desk-wm desk))
     (setf (desk-homes desk) (homes-once-closed (desk-homes desk) (leaf-name window))))
   (display-step :detach 2 (desk (place :place))
     (destructuring-bind (window . cell) place
       (let ((context (cell-context (desk-wm desk) cell)))
         (note-guest desk window (cell-name desk cell) :guest-detached)
         (setf (desk-homes desk)
               (with-homes (desk-homes desk) (leaf-name window) (context-id context) '()))
         (detach-from-context (desk-wm desk) (list window) context))))
   (display-step :move 2 (desk (place :place) (side :side))
     (destructuring-bind (window . cell) place
       (when (cell-tile-p cell window)
         (edit-tree cell (lambda (tree) (tree-move tree window side))))))
   (display-step :float 2 (desk (place :item))
     (destructuring-bind (item . cell) place
       (toggle-floating-in-cell (desk-wm desk) (wm-seat (desk-wm desk)) (list item) cell)))
   (display-step :send-to-display 4 (desk (place :item) (name :connected))
     (destructuring-bind (item . from) place
       (let* ((wm (desk-wm desk))
              (context (cell-context wm from))
              (monitor (monitor-on wm name)))
         (send-item desk item from (if (overlay-context-p context)
                                      (context-cell context monitor)
                                      (presented-cell wm monitor))))))
   (display-step :send-to-its-other-cell 2 (desk (held :held-twice))
     (apply #'send-item desk held))
   (display-step :send-to-context 3 (desk (place :item) (context :context))
     (destructuring-bind (item . from) place
       (let ((wm (desk-wm desk)))
         (send-item desk item from
                    (landing-cell wm context (orrery.wm::cell-monitor wm from))))))
   (display-step :send-to-overlay 3 (desk (place :item) (overlay :overlay))
     (destructuring-bind (item . from) place
       (let ((to (overlay-cell (desk-wm desk) overlay)))
         (send-recorded
          desk (item-windows item) from to
          (lambda () (orrery.commands::send-to-overlay (list item) from to))))))
   (display-step :move-to-output 3 (desk (name :designator) (window :focusable)
                                         (level :level) (run-p :run))
     (send-by-command desk #'move-to-output name window level run-p))
   (display-step :carry-to-output 3 (desk (name :designator) (window :focusable)
                                          (level :level) (run-p :run))
     (send-by-command desk #'carry-to-output name window level run-p))
   (display-step :move-across 3 (desk (side :sideways-first) (window :focusable)
                                      (level :level) (run-p :run))
     (move-across desk side window level run-p))
   (display-step :focus-output 1 (desk (name :designator))
     (focus-output name))
   ;; Holds. The command is the focused display's, so the keyboard goes to one first.
   (display-step :toggle-hold 2 (desk (name :connected))
     (focus-output name)
     (toggle-hold-recorded desk))
   (display-step :jump 5 (desk (place :jumpable) (behaviour :behaviour))
     (destructuring-bind (window . cell) place
       (jump-recorded desk window cell behaviour)))
   ;; Marks (*MARKING*)
   (display-step :minimise 4 (desk (place :item))
     (destructuring-bind (item . cell) place
       (minimise-item (desk-wm desk) cell item)
       (change-marks desk cell (orrery.model::item-leaves item)
                     (lambda (fullscreen maximized minimised-p &rest shades)
                       (if (container-p item)
                           (list* fullscreen maximized minimised-p (container-id item) shades)
                           (list* fullscreen maximized t shades))))))
   (display-step :restore 4 (desk (place :out-of-view))
     (destructuring-bind (window . cell) place
       (destructuring-bind (context . name) (cell-name desk cell)
         (let ((opened (nthcdr 4 (assoc (list (leaf-name window) context name)
                                        (desk-marks desk) :test #'equal))))
           (restore-item cell window (desk-wm desk))
           (change-marks desk cell (list window)
                         (lambda (fullscreen maximized minimised-p &rest shades)
                           (declare (ignore minimised-p))
                           (list* fullscreen maximized nil shades)))
           (change-marks desk cell (leaves-of cell)
                         (lambda (fullscreen maximized minimised-p &rest shades)
                           (list* fullscreen maximized minimised-p
                                  (only-in shades opened))))))))
   (display-step :toggle-zoom 5 (desk (place :place) (zoom :zoom))
     (destructuring-bind (window . cell) place
       (edit-marks cell window
                   (lambda (marks)
                     (toggled-marks marks
                                    (orrery.model::occurrence-zoom
                                     window marks #'orrery.wm::window-zoom-requested-p)
                                    zoom)))
       (change-marks desk cell (list window)
                     (lambda (fullscreen maximized &rest others)
                       (append (zooms-toggled zoom fullscreen maximized) others)))))
   ;; What is shown, and where the user is, which changes no home but a travelling pad's.
   (display-step :switch 3 (desk (context :context))
     (switch-to-context (desk-wm desk) context))
   (display-step :focus-display 2 (desk (name :connected))
     (focus-monitor (wm-seat (desk-wm desk)) (monitor-on (desk-wm desk) name) (desk-wm desk)))
   (display-step :focus-window 2 (desk (window :window))
     (user-focus (wm-seat (desk-wm desk)) window (desk-wm desk)))
   (display-step :summon 3 (desk (pad :pad))
     (let* ((wm (desk-wm desk))
            (name (monitor-connector (focused-monitor wm))))
       (summon-pad pad (wm-seat wm) wm nil nil (travels-p pad))
       (when (travels-p pad)
         (when (loop for (nil context . homes) in (desk-homes desk)
                     thereis (and (equal context (context-id pad))
                                  (only-in homes (cons name (connected-names desk)))))
           (note-reached :pad-summoned-while-its-display-is-away))
         (setf (desk-homes desk)
               (homes-once-summoned (desk-homes desk) (context-id pad) name))))))
  "Each step a run may take (DISPLAY-STEP). To add one, add its entry.")

(defparameter *coming-and-going* '(:unplug :plug :announce :identify :restart :alter)
  "The steps of a run without edits.")

(defparameter *marking* '(:minimise :restore :toggle-zoom)
  "The steps that change marks and no place.")

(defparameter *showing-only* '(:toggle-hold)
  "The steps that change what is shown, and neither a place nor a mark.")

(defun note-layout (desk name)
  "Once the step NAME was done to DESK's WM, and before it settles: when it was an edit that
puts windows elsewhere, have the record of marks say how its cells have them. All were as the
record said before it. The step of a display that comes or goes, or that changes marks, is
told to the record alone, and one of *SHOWING-ONLY* changes none."
  (unless (member name (append '(:nothing :connect-all) *coming-and-going* *marking*
                               *showing-only*))
    (setf (desk-marks desk) (marks-of-cells (desk-wm desk)))))

(defun take-step (desk step)
  "Do STEP, (NAME RAW...), to DESK."
  (destructuring-bind (name &rest raws) step
    (destructuring-bind (weight kinds function) (rest (assoc name *display-steps*))
      (declare (ignore weight))
      (let ((choices (mapcar (lambda (kind) (step-choices desk kind)) kinds)))
        (when (every #'identity choices)
          (apply function desk (mapcar (lambda (values raw) (values (nth-modulo values raw)))
                                       choices raws))
          (note-layout desk name))))))

;;; What is checked after each step

(defun settling-fault (desk)
  "Settle DESK's WM and its record. What is wrong then, or NIL: what the step found, what
SETTLED-FAULT finds, an order of use that the settling changed, or a leaf that is not where
its homes stand or not marked as the record says."
  (flet ((order () (mapcar #'monitor-connector (wm-monitors (desk-wm desk)))))
    (let* ((before (record-new-displays desk (order)))
           ;; a display that is new to the WM is the one used least, by connector
           (order (append before (only-in (connected-names desk) before)))
           (fault (fault-once-settled (desk-wm desk)))
           (after (order))
           (settled (settled-hosts (desk-displays desk) order (desk-waiting desk))))
      (settle-marks desk settled order)
      (setf (desk-displays desk) settled)
      (when (loop for (host . homes) in (stays desk)
                  thereis (member host homes :test #'equal))
        (note-reached :two-homes-on-one-of-them))
      (or (desk-fault desk)
          fault
          (unless (equal after (only-in order (only-in order after)))
            (format nil "the settling changed the order of use from ~S to ~S" order after))
          (record-fault "where their homes stand" (places (desk-wm desk))
                        (expected-places (desk-homes desk) (desk-displays desk)))
          (record-fault "marked as they should be"
                        (marks-in-sight (marks-of-cells (desk-wm desk)))
                        (marks-in-sight (desk-marks desk)))))))

(defun record-fault (what found expected)
  "What is wrong with what was FOUND, WHAT the record says of the leaves and EXPECTED what it
has of it, or NIL."
  (let ((wrong (only-in found expected))
        (missing (only-in expected found)))
    (when (or wrong missing (repeated-p found))
      (format nil "not ~A: ~S, missing: ~S" what wrong missing))))

;;; What the queries and the feed say of each step. The client below keeps what the events
;;; tell it and nothing else; only what the design lets it miss is left out (FEED-FAULT).

(defun expected-outputs (wm)
  "The items the outputs of WM should have, worked out from the running WM and not from a
snapshot."
  (loop for monitor in (monitors-by-position
                        (loop for monitor in (wm-monitors wm)
                              when (monitor-output monitor)
                                collect (cons monitor (orrery.wm::monitor-rect monitor))))
        for rect = (orrery.wm::monitor-rect monitor)
        for pad = (shown-pad wm monitor)
        collect (list :name (monitor-connector monitor)
                      :description (monitor-description monitor)
                      :x (rect-x rect) :y (rect-y rect)
                      :width (rect-width rect) :height (rect-height rect)
                      :context (context-id (cell-context wm (presented-cell wm monitor)))
                      :held (and (monitor-held-context monitor) t)
                      :focused (eq monitor (focused-monitor wm))
                      :pad (and pad (context-id pad)))))

(defstruct (client (:constructor make-client ()))
  "What a subscriber of the feed keeps: CONTEXTS and WINDOWS by id, as the events give them,
ORDER the ids of the sequence, and FACTS, a plist of the rest."
  (contexts '())
  (windows '())
  (order '())
  (facts '()))

(defun known (items id)
  "The item of ITEMS whose id is ID; an error when there is none."
  (or (find id items :key (lambda (item) (getf item :id)) :test #'equal)
      (error "An event tells of ~S, which the client does not know." id)))

(defun replaced-item (items item)
  "ITEMS with ITEM for the one of its id, which must be there."
  (substitute item (known items (getf item :id)) items))

(defun with-item (item key value)
  "A copy of ITEM with VALUE for KEY."
  (let ((item (copy-list item)))
    (setf (getf item key) value)
    item))

(defun sequence-item-p (context)
  (eq :sequence (getf context :role)))

(defun focus-kept (facts)
  "What a client keeps of the focus FACTS tell: the ids of the window and the context, and
the rest."
  (list (getf (getf facts :window) :id) (getf (getf facts :context) :id)
        (getf facts :layer) (getf facts :locked) (getf facts :since)))

(defun snapshot-said (desk snapshot)
  "The snapshot event of SNAPSHOT, made once for the snapshot DESK asked about last, which is
as a rule the one the next step starts from."
  (unless (eq snapshot (car (desk-said desk)))
    (setf (desk-said desk) (cons snapshot (first (change-events nil snapshot)))))
  (cdr (desk-said desk)))

(defun client-of (event)
  "The client that has only read EVENT, a snapshot event."
  (destructuring-bind (name &key contexts windows outputs current current-since keymap focus
                              tiers idle config-loaded &allow-other-keys)
      event
    (assert (eq :snapshot name))
    (let ((client (make-client)))
      (setf (client-contexts client) contexts
            (client-windows client) windows
            (client-order client) (loop for context in contexts
                                        when (sequence-item-p context)
                                          collect (getf context :id))
            (client-facts client)
            (list :outputs outputs :current (getf current :id) :current-since current-since
                  :keymap keymap :focus (focus-kept focus)
                  :tiers (loop for tier in tiers
                               collect (cons (getf tier :tier) (getf tier :shown)))
                  :idle (list (getf idle :idle) (getf idle :since))
                  :config-loaded config-loaded))
      client)))

(defun hear (client event)
  "Have CLIENT read EVENT. An item an event carries replaces the client's, but for the
contexts a window is attached to, which only window_attached and window_detached change."
  (destructuring-bind (name &rest facts &key context window &allow-other-keys) event
    (flet ((fact (key value) (setf (getf (client-facts client) key) value))
           (attached (function)
             (let ((before (getf (known (client-windows client) (getf window :id)) :contexts)))
               (setf (client-windows client)
                     (replaced-item (client-windows client)
                                    (with-item window :contexts
                                      (funcall function before (list (getf context :id)))))))))
      (ecase name
        (:context-opened
         (push context (client-contexts client))
         (when (sequence-item-p context)
           (let ((at (min (1- (getf context :position)) (length (client-order client)))))
             (setf (client-order client)
                   (append (subseq (client-order client) 0 at)
                           (list (getf context :id))
                           (nthcdr at (client-order client)))))))
        ((:context-renamed :context-changed)
         (setf (client-contexts client) (replaced-item (client-contexts client) context)))
        (:context-closed
         (setf (client-contexts client)
               (remove (known (client-contexts client) (getf context :id))
                       (client-contexts client))
               (client-order client)
               (remove (getf context :id) (client-order client) :test #'equal)))
        (:contexts-reordered (setf (client-order client) (getf facts :contexts)))
        (:window-opened (push window (client-windows client)))
        (:window-closed
         (setf (client-windows client)
               (remove (known (client-windows client) (getf window :id))
                       (client-windows client))))
        ((:window-title :window-changed :window-minimised :window-restored :window-zoomed)
         (let ((before (known (client-windows client) (getf window :id))))
           (setf (client-windows client)
                 (replaced-item (client-windows client)
                                (with-item window :contexts (getf before :contexts))))))
        (:window-attached (attached #'union-of-ids))
        (:window-detached (attached #'difference-of-ids))
        (:layout-changed)
        (:outputs (fact :outputs (getf facts :outputs)))
        (:context-switched
         (fact :current (getf context :id))
         (fact :current-since (getf facts :since)))
        (:tier-changed
         (setf (rest (assoc (getf facts :tier) (getf (client-facts client) :tiers)))
               (getf facts :shown)))
        (:idle (fact :idle (list (getf facts :idle) (getf facts :since))))
        (:keymap (fact :keymap facts))
        (:focus (fact :focus (focus-kept facts)))
        (:config-loaded (fact :config-loaded (getf facts :config-loaded)))))))

(defun union-of-ids (ids more)
  (union ids more :test #'equal))

(defun difference-of-ids (ids less)
  (set-difference ids less :test #'equal))

(defun holding-monitors (snapshot window context)
  "The ids of the monitors whose cell of the context of the id CONTEXT holds the window of
the id WINDOW in SNAPSHOT."
  (let ((struct (car (find window (orrery.model::snapshot-windows snapshot)
                           :key (lambda (entry) (orrery.model::window-facts-id (cdr entry)))
                           :test #'equal)))
        (live (find context (orrery.model::snapshot-contexts snapshot)
                    :key #'orrery.model::live-context-id :test #'equal)))
    (and struct live
         (loop for cell in (orrery.model::live-context-cells live)
               when (member struct (orrery.model::cell-facts-windows cell))
                 collect (orrery.model::cell-facts-monitor cell)))))

(defun same-ids-p (a b)
  (null (set-exclusive-or a b :test #'equal)))

(defun window-difference (kept fresh old new said)
  "The first fact of the window item FRESH, of the snapshot NEW, that the client's KEPT does
not have, or NIL; OLD is the snapshot before. Left out is what the design lets a client
miss: its width, height, pid and identifier, which no event tells of; its output when it
came into sight or went out of it, and so had or has none (SAID is the snapshot event of OLD); and its marks
in a context where the cells that hold it are not those of OLD, since marks are compared between cells
that hold it in both, and one that arrives marked, or leaves where it was, has no event."
  (let ((id (getf fresh :id)))
    (cond ((find-if-not (lambda (key) (equal (getf kept key) (getf fresh key)))
                        '(:app-id :title :attributes :classifications
                          :classification-sources)))
          ((not (same-ids-p (getf kept :contexts) (getf fresh :contexts))) :contexts)
          ((and (not (equal (getf kept :output) (getf fresh :output)))
                (getf fresh :output)
                (let ((before (find id (getf (rest said) :windows)
                                    :key (lambda (item) (getf item :id)) :test #'equal)))
                  (or (null before) (getf before :output))))
           :output)
          (t (loop for key in '(:minimised :fullscreen :maximised)
                   when (loop for context in (set-exclusive-or (getf kept key) (getf fresh key)
                                                               :test #'equal)
                              thereis (same-ids-p (holding-monitors old id context)
                                                  (holding-monitors new id context)))
                     return key)))))

(defun client-difference (client desk old new)
  "What CLIENT, which read the events from the snapshot OLD of DESK's WM to NEW, has wrong of
NEW, a string, or NIL. Besides what WINDOW-DIFFERENCE leaves out, the positions of the contexts
are, when the sequence gained or lost one: context_opened gives the new one's alone."
  (let* ((said (snapshot-said desk old))
         (before (client-of said))
         (fresh (client-of (snapshot-said desk new))))
    (flet ((by-id (items)
             (sort (copy-list items) #'string< :key (lambda (item) (getf item :id))))
           (unplaced (context) (with-item context :position nil))
           (wrong (what kept now)
             (format nil "the client's ~(~A~) are ~S, not ~S" what kept now)))
      (let ((contexts (by-id (mapcar #'unplaced (client-contexts client))))
            (contexts-now (by-id (mapcar #'unplaced (client-contexts fresh))))
            (windows (by-id (client-windows client)))
            (windows-now (by-id (client-windows fresh))))
        (cond ((not (equal contexts contexts-now)) (wrong :contexts contexts contexts-now))
              ((and (same-ids-p (client-order before) (client-order fresh))
                    (not (equal (client-order client) (client-order fresh))))
               (wrong :order (client-order client) (client-order fresh)))
              ((not (equal (mapcar (lambda (window) (getf window :id)) windows)
                           (mapcar (lambda (window) (getf window :id)) windows-now)))
               (wrong :windows windows windows-now))
              ((loop for kept in windows
                     for now in windows-now
                     for key = (window-difference kept now old new said)
                     when key
                       return (format nil "the client's ~(~A~) of ~A is ~S, not ~S" key
                                      (getf now :id) (getf kept key) (getf now key))))
              (t (loop for (key value) on (client-facts fresh) by #'cddr
                       for kept = (getf (client-facts client) key)
                       unless (equal kept value)
                         return (wrong key kept value))))))))

(defun outputs-event-fault (events old new)
  "What is wrong with the outputs events among EVENTS, those from the snapshot OLD to NEW:
there is one, with the items of NEW, exactly when OUTPUTS-FACT differs."
  (let ((sent (remove :outputs events :key #'first :test-not #'eq))
        (items (outputs-fact new)))
    (cond ((/= (length sent) (if (equal (outputs-fact old) items) 0 1))
           (format nil "~D outputs events from ~S to ~S" (length sent) (outputs-fact old) items))
          ((and sent (not (equal (getf (rest (first sent)) :outputs) items)))
           (format nil "the outputs event has ~S, not ~S" sent items)))))

(defun feed-fault (desk old)
  "Publish the state of DESK's WM, as the manage sequence that ends a step does, and answer
what is wrong with what the queries and the feed then say, a string, or NIL. OLD is what the
WM had published before the step, or NIL, as at the start and after a restart. The query
itself is asked only then: it serves OUTPUTS-FACT, which is checked after every step."
  (let* ((wm (desk-wm desk))
         (*wm* wm)
         (orrery.wm::*linger-margin* 15000))
    (orrery.wm::publish-state wm)
    (let* ((published (orrery.wm::wm-published-state wm))
           ;; where nothing was published, taken anew, so that a change let pass is seen
           (new (if (eq old published)
                    (orrery.model::snapshot-with
                     (orrery.wm::state-snapshot wm)
                     :lingers (orrery.model::snapshot-lingers published))
                    published))
           (items (expected-outputs wm)))
      (cond ((not (equal items (outputs-fact new)))
             (format nil "the outputs are ~S, not ~S" (outputs-fact new) items))
            ((not old)
             (unless (equal items (orrery.commands::outputs))
               (format nil "the query answers ~S, not ~S" (orrery.commands::outputs) items)))
            (t
             (let ((events (unless (eq old published) (change-events old published))))
               (or (outputs-event-fault events old new)
                   (let ((client (client-of (snapshot-said desk old))))
                     (dolist (event events)
                       (hear client event))
                     (client-difference client desk old new)))))))))

(defun step-fault (desk step &optional (check (constantly nil)))
  "Take STEP in DESK and settle. What is wrong then, a string, or NIL: a failure anywhere, a
SETTLING-FAULT, what CHECK, a function of DESK, answers, or a FEED-FAULT."
  (let* ((fault nil)
         (wm (desk-wm desk))
         (published (orrery.wm::wm-published-state wm))
         (requests (requests-sent
                    *reap-requests*
                    (lambda ()
                      (let ((*wm* (desk-wm desk)))
                        (take-step desk step))
                      ;; a restart makes another WM
                      (let ((*wm* (desk-wm desk)))
                        (setf fault (or (settling-fault desk)
                                        (funcall check desk)
                                        (feed-fault desk (and (eq wm (desk-wm desk))
                                                              published))))))))
         (defect (harness-defect requests)))
    (when (or defect fault)
      (format nil "after ~S: ~@[~S ~]~@[~A~]" step defect fault))))

(defun steps-fault (desk steps &optional (check (constantly nil)))
  "The first STEP-FAULT of DESK as it is and after each of STEPS."
  (loop for step in (cons '(:nothing) steps)
        thereis (step-fault desk step check)))

;;; How a run starts

(defun number-from (variable default)
  "The number the environment VARIABLE holds, or DEFAULT."
  (let ((text (uiop:getenv variable)))
    (if text (parse-integer text) default)))

(defun random-layout (windows)
  "A tree literal of WINDOWS, its rules, params, weights and widths random; of three or more,
the last two are in a container."
  (flet ((children (items)
           (mapcar (lambda (item) (child-literal item (random-weight) (random-width))) items)))
    (let* ((rules '(share-h share-v tabbed master-stack))
           (root (alexandria:random-elt (cons 'run-h rules)))
           (inner (alexandria:random-elt rules))
           (pair (and (cddr windows) (last windows 2))))
      (list* root (random-params root)
             (children (append (butlast windows (length pair))
                               (and pair (list (list* inner (random-params inner)
                                                      (children pair))))))))))

(defun mark-at-random (wm)
  "Give some windows of WM zooms, or minimise them, each the same in every cell that holds it,
and minimise some containers and embeds."
  (flet ((mark (cell item marks) (edit-marks cell item (constantly marks))))
    (dolist (window (wm-windows wm))
      (when (chance-p 3)
        (let ((marks (alexandria:random-elt
                      '((:minimised :on) (:fullscreen :on) (:maximized :on)
                        (:maximized :on :fullscreen :off) (:minimised :on :maximized :on)))))
          (dolist (cell (window-cells wm window))
            (mark cell window marks)))))
    (dolist (cell (wm-cells wm))
      (dolist (item (append (remove-if-not #'container-p (items-in cell))
                            (tree-embeds (cell-tree cell))))
        (when (chance-p 3)
          (mark cell item '(:minimised :on)))))))

(defun started-run (held-p)
  "A run on two to four displays, by the random state. Each display tiles one to three windows
of the first context; other windows have two homes in a context, or three, or are in a second
context too; two float there in a container, one is pinned and floats there too, one is in a
pad that travels and others in one that does not. Sometimes the first context embeds a cell
of another. With HELD-P, and at times without, one display holds the context \"web\", which
the others do not show, and the pad that travels is shown where its window is. Some
have marks (MARK-AT-RANDOM)."
  (let* ((names (subseq *display-names* 0 (random-between 2 4)))
         (wm (make-test-wm
              :outputs (loop for name in names collect (list name (display-area name)))
              :contexts (if (chance-p 2) '((:name "web")) '((:name "web") (:name "mail")))))
         (desk (make-desk wm (loop for name in *display-names*
                                 for connected-p = (member name names :test #'equal)
                                 collect (list name connected-p nil))))
         (near (current-context wm))
         (pads (list (ensure-pad "app" wm) (ensure-pad "notes" wm))))
    ;; a display first met here has a description, one plugged in later none
    (dolist (name names)
      (setf (monitor-description (monitor-on wm name)) name))
    (labels ((window ()
               (let ((window (new-window desk)))
                 (setf (orrery.wm::window-new-p window) nil)
                 window))
             (one-of (items) (alexandria:random-elt items))
             (cell (context name) (context-cell context (monitor-on wm name)))
             (float-in (context &optional (item (window)))
               (let ((name (one-of names)))
                 (add-floats (cell context name) (floats-in-box (list item)))
                 name)))
      (dolist (name names)
        (let ((windows (loop repeat (random-between 1 3) collect (window))))
          (edit-tree (cell near name) (constantly (tree-of (random-layout windows))))))
      (loop for count in (list 1 2 2 3)
            for window = (window)
            for context = (one-of (butlast (context-sequence wm)))
            do (dolist (name (alexandria:shuffle (copy-list names)))
                 (when (plusp count)
                   (decf count)
                   (tile-last (cell context name) window)))
               (when (chance-p 3)
                 (tile-last (cell (find-context wm "web") (one-of names)) window)))
      (float-in near `(share-v () ,(window) ,(window)))
      (let ((pin (window)))
        (float-in (pinned-context wm) pin)
        (float-in near pin))
      (loop repeat (random-between 0 2) do (float-in (second pads)))
      (when (chance-p 2)
        (tile-last (cell near (one-of names)) (embed-of wm "web" (one-of names))))
      (mark-at-random wm)
      (focus-monitor (wm-seat wm) (monitor-on wm (one-of names)) wm)
      (let ((name (float-in (first pads))))
        (when (or held-p (chance-p 3))
          (hold wm "web" (one-of names))
          (show-on wm (first pads) name))))
    ;; every cell that holds a leaf at first is a home of it
    (loop for (leaf context name) in (places wm)
          for homes = (desk-homes desk)
          do (setf (desk-homes desk)
                   (with-homes homes leaf context (cons name (homes-in homes leaf context)))))
    (setf (desk-marks desk) (marks-of-cells wm))
    desk))

(defun random-steps (names)
  "The random steps of one run, each of one of NAMES: its name and a raw integer for each kind."
  (loop with entries = (loop for name in names
                             for entry = (assoc name *display-steps*)
                             append (make-list (second entry) :initial-element entry))
        repeat (number-from "ORRERY_DISPLAY_STEPS" 12)
        collect (destructuring-bind (name weight kinds function)
                    (alexandria:random-elt entries)
                  (declare (ignore weight function))
                  (cons name (loop repeat (length kinds) collect (random 1000))))))

(defmacro with-run-of ((seed) &body body)
  "Run BODY with the random state SEED gives, and the configuration a manage sequence reads."
  `(let ((*random-state* (sb-ext:seed-random-state ,seed)))
     (with-manage-config ,@body)))

;;; Many runs, and the fewest steps of one that fails

(defparameter *display-runs* 120
  "How many runs each property makes in the ordinary suite, which reach all they must.")

(defun fewest-steps (steps fails-p)
  "STEPS less all that can go, halves first and then one at a time, while FAILS-P accepts
what is left."
  (loop with size = (max 1 (floor (length steps) 2))
        for fewer = (loop for from from 0 below (length steps) by size
                          for others = (append (subseq steps 0 from)
                                               (nthcdr (+ from size) steps))
                          when (funcall fails-p others) return (list others))
        do (cond (fewer (setf steps (first fewer)))
                 ((= size 1) (return steps))
                 (t (setf size (floor size 2))))))

(defun check-runs (fault-of required)
  "Check that FAULT-OF, the name of a function of a seed and steps, finds no fault in run
after run, and that together they reach each event of REQUIRED. The first fault ends it, and
is reported with the form that gives it again in the fewest steps."
  (let ((count (number-from "ORRERY_DISPLAY_RUNS" *display-runs*))
        (*reached* '()))
    (loop for seed from (number-from "ORRERY_DISPLAY_SEED" 1)
          repeat count
          do (multiple-value-bind (fault steps) (funcall fault-of seed)
               (when fault
                 (let ((fewest (fewest-steps steps (lambda (steps)
                                                     (funcall fault-of seed steps))))
                       (*package* (find-package :keyword)))
                   (fail "~A~%To run it again: ~S" (funcall fault-of seed fewest)
                         `(,fault-of ,seed ',fewest))
                   (return))))
          finally (if (>= count *display-runs*)
                      (is (null (set-difference required *reached*)) "no run reached ~S"
                          (set-difference required *reached*))
                      (pass)))))

(test a-failing-run-is-shortened-to-the-steps-it-needs
  (flet ((fewest (steps &rest needed)
           (fewest-steps steps (lambda (steps) (subsetp needed steps)))))
    (is (equal '(3 8) (fewest '(1 2 3 4 5 6 7 8 9) 3 8)))
    (is (equal '() (fewest '(1 2 3))))))

;;; The first property: any steps

(defun run-fault (seed &optional (steps nil given-p))
  "What goes wrong in the run of SEED, a string, or NIL; and the steps it takes, which are
STEPS when given."
  (with-run-of (seed)
    (let* ((desk (started-run nil))
           (steps (if given-p steps (random-steps (mapcar #'first *display-steps*)))))
      (values (steps-fault desk steps) steps))))

(test each-window-is-where-its-homes-stand-whatever-comes-and-goes
  ;; settle-monitors against the record of homes, which has its own standing-monitor
  (check-runs 'run-fault
              '(:a-host-with-guests-goes :two-return-in-one-step :returns-before-its-host
                :returns-before-its-guest :guest-sent-away :sent-to-where-it-is-a-guest
                :guest-detached :guest-closed :two-homes-on-one-of-them :all-displays-gone
                :restart-with-a-display-away :pad-summoned-while-its-display-is-away
                :an-identity-comes-late :home-in-another-zoom :home-minimised :home-in-view
                :home-in-a-minimised-container :returns-with-marks-of-its-own
                :sent-by-command :moved-across :taken-over :waits-to-take-over
                :new-beside-another :a-hold-set :a-hold-released :a-held-display-unplugged
                :a-held-display-returned :released-to-another-context :brought-by-a-jump
                :a-jump-refused :an-output-moved :a-display-described-anew)))

;;; The second: displays come and go, nothing is edited, and all is as at first

(defun kept-facts (desk ids)
  "What a run without edits must end with as it began: for each monitor of IDS, which another
display may have taken over, its hold, its pad and whether that shows, and for each context
what the cell there has, the containers with their ids, and what it owes or has displaced."
  (let ((wm (desk-wm desk)))
    (flet ((id (context) (and context (context-id context)))
           (name (form)
             (sublis (loop for window in (wm-windows wm)
                           collect (cons window (window-identifier window)))
                     form)))
      (loop for name in ids
            for monitor = (orrery.wm::monitor-by-id wm name)
            collect (list name
                          :hold (id (monitor-held-context monitor))
                          :pad (id (monitor-current-pad monitor))
                          :pad-shown (monitor-pad-shown-p monitor))
            append (loop for context in (sort (copy-list (all-contexts wm)) #'string<
                                              :key #'context-id)
                         for cell = (context-cell context monitor)
                         collect (list name (id context)
                                       :tree (name (detailed-tree-form (cell-tree cell)))
                                       :floats (loop for entry in (cell-floating cell)
                                                     collect (name (detailed-child-form entry))
                                                     collect (rect-form (child-box entry)))
                                       :guests (length (cell-guests cell))
                                       :displaced (and (cell-displacement cell) t)))))))

(defun hold-fault (desk id held)
  "What is wrong with the hold of the monitor of ID of DESK on the context of the id HELD: it
is not recorded, or the display is connected and does not show it; or NIL."
  (let* ((wm (desk-wm desk))
         (monitor (orrery.wm::monitor-by-id wm id))
         (context (context-by-id wm held)))
    (cond ((not (and monitor (eq context (monitor-held-context monitor))))
           "the hold is forgotten")
          ((and (monitor-output monitor)
                (not (eq (context-cell context monitor) (presented-cell wm monitor))))
           "the display does not show what it holds"))))

(defun return-fault (seed &optional (steps nil given-p))
  "What goes wrong in the run of SEED without edits, a string, or NIL; and the steps it takes,
which are STEPS when given. Then every display is connected again."
  (with-run-of (seed)
    (let* ((desk (started-run t))
           (steps (if given-p steps (random-steps *coming-and-going*)))
           (ids (loop for name in (connected-names desk)
                      collect (monitor-id (monitor-on (desk-wm desk) name))))
           (facts (kept-facts desk ids))
           (holder (find-if #'monitor-held-context (wm-monitors (desk-wm desk))))
           (id (monitor-id holder))
           (held (context-id (monitor-held-context holder))))
      (flet ((hold-fault (desk) (hold-fault desk id held))
             (facts-fault (desk)
               (loop for before in facts
                     for now in (kept-facts desk ids)
                     unless (equal before now)
                       return (format nil "not as at first: ~S~%but ~S" before now))))
        (values (or (steps-fault desk steps #'hold-fault)
                    (step-fault desk '(:connect-all) #'facts-fault))
                steps)))))

(test what-was-there-at-first-is-there-once-every-display-is-back
  ;; the trees and the floats with their marks, the held context and the pads, and no guest
  (check-runs 'return-fault
              '(:a-host-with-guests-goes :two-return-in-one-step :returns-before-its-host
                :returns-before-its-guest :two-homes-on-one-of-them :all-displays-gone
                :restart-with-a-display-away :saved-with-a-hold-away
                :an-identity-comes-late :home-in-a-minimised-container :taken-over
                :waits-to-take-over :new-beside-another :an-output-moved
                :a-display-described-anew)))
