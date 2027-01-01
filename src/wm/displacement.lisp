(in-package #:orrery.wm)

;;; Displays come and go: what a cell holds moves to another display's cell when its own
;;; goes, and comes back when it returns. What moves and what it is owed to is decided on
;;; trees alone, in src/model/displacement.lisp; here it is done to the WM. See SL-058's
;;; design § Displays come and go.

(defun cell-contents (cell)
  "What CELL holds, as DISPLACE and TAKE-BACK take it."
  (contents (cell-tree cell) (cell-floating cell) (cell-guests cell)))

(defun store-contents (cell contents)
  "Make CONTENTS what CELL holds, writing only what differs."
  (let ((leaving (only-in (contents-leaves (cell-contents cell)) (contents-leaves contents)
                          :test #'same-leaf-p)))
    (when leaving
      (expect-departure cell leaving)))
  (store-collections cell (contents-tree contents) (contents-floating contents))
  (setf (cell-guests cell) (contents-guests contents)))

(defun hosts-from (monitor)
  "MONITOR, its host, that one's, and so on. The cells of the last have the windows of the
rest: by HOST alone, whichever of them are connected."
  (loop for host = monitor then (monitor-host host)
        while host collect host))

;;; 1. Which monitor each output is

(defun drop-lost-outputs (wm)
  "Take from each monitor of WM an output that WM no longer has."
  (dolist (monitor (lost-monitors wm))
    (setf (monitor-output monitor) nil)))

(defun lost-monitors (wm)
  "The monitors of WM whose output river has removed."
  (remove-if (lambda (output) (or (null output) (member output (wm-outputs wm))))
             (wm-monitors wm) :key #'monitor-output))

(defun new-outputs (wm)
  "The outputs of WM that no monitor has and that can have one: river has said which display
each is, and its size."
  (remove-if-not (lambda (output)
                   (and (output-identity output)
                        (plusp (output-width output))
                        (plusp (output-height output))))
                 (unmatched-outputs wm)))

(defun monitor-for-unknown (wm)
  "The monitor of WM for a display that is none of its own: with one connected, a new one.
With none, the one used last, the FOCUSED-MONITOR, which that display has taken over, or NIL
while an output is still to say which display it is, or its size: it may be that monitor's."
  (cond ((connected-monitors wm) (add-monitor wm))
        ((only-in (unmatched-outputs wm) (new-outputs wm)) nil)
        (t (focused-monitor wm))))

(defun match-outputs (wm)
  "Give each of WM's NEW-OUTPUTS the monitor it is (MATCHED-MONITORS), and then each that is
none MONITOR-FOR-UNKNOWN, which may leave it for a later run."
  (let ((matches (matched-monitors
                  (loop for output in (new-outputs wm)
                        collect (cons output (output-identity output)))
                  (loop for monitor in (wm-monitors wm)
                        unless (monitor-output monitor)
                          collect (cons monitor (display-identity
                                                 (monitor-connector monitor)
                                                 (monitor-description monitor)))))))
    ;; the remembered ones first: one connected then, no other takes over a monitor
    (loop for (output . known) in (append (remove nil matches :key #'cdr)
                                          (remove-if #'cdr matches))
          for monitor = (or known (monitor-for-unknown wm))
          for identity = (output-identity output)
          when monitor
            do (setf (monitor-output monitor) output
                     (monitor-connector monitor) (display-identity-connector identity)
                     (monitor-description monitor) (display-identity-description identity)))))

;;; 2. What a display that returns takes back

(defun shows-one-of-p (wm window leaves)
  "True when one of LEAVES is WINDOW, or an embed of a context of WM that holds it."
  (some (lambda (leaf)
          (if (embed-p leaf)
              (let ((context (context-by-id wm (embed-context-id leaf))))
                (and context (context-holds-window-p context window)))
              (eq leaf window)))
        leaves))

(defun displacement-to-take-back (wm cell)
  "CELL's displacement, without the ids of the containers that another cell of WM has: one
moved there keeps its id."
  (displacement-without-ids
   (cell-displacement cell)
   (lambda (id)
     (some (lambda (other) (forest-container (cell-tree other) (cell-floating other) id))
           (remove cell (wm-cells wm))))))

(defun contents-to-take-back (context cell standing)
  "What CELL, of CONTEXT, has for the monitors of the ids STANDING to take from. A window is
in one cell of the pins or of a pad: it goes with the first of its displays to return, and
leaves the others."
  (let ((held (cell-contents cell)))
    (if (overlay-context-p context)
        (owed-only-to held standing)
        held)))

(defun take-windows-back (wm monitor)
  "Give MONITOR of WM, connected again, what its cells had, from the cells that have it; it
has no host then, which ends its displacements (DROP-SETTLED-DEBTS)."
  (let* ((hosts (hosts-from monitor))
         (host (first (last hosts)))
         (standing (loop for other in (wm-monitors wm)
                         when (member monitor (hosts-from other))
                           collect (monitor-id other))))
    (dolist (context (all-contexts wm))
      (let ((home (context-cell context monitor))
            (from (context-cell context host)))
        (when (cell-displacement home)
          (multiple-value-bind (back left)
              (take-back (displacement-to-take-back wm home)
                         (monitor-id monitor) standing
                         (contents-to-take-back context from standing)
                         (monitor-id host))
            (store-contents from left)
            (store-contents home back)
            (flet ((of-p (contents)
                     (let ((leaves (contents-leaves contents)))
                       (lambda (window) (shows-one-of-p wm window leaves)))))
              (move-occurrences wm from home :going-p (of-p back) :staying-p (of-p left)))))))
    (setf (monitor-host monitor) nil)))

;;; 3. Where the windows of a display that went go

(defun homeless-monitors (wm)
  "The monitors of WM whose windows are still to go to another's cells: none while it is not
known which display each output is (DISPLAYS-KNOWN-P)."
  (when (displays-known-p wm)
    (remove-if (lambda (monitor) (or (monitor-output monitor) (monitor-host monitor)))
               (wm-monitors wm))))

(defun displace-monitor (wm monitor host)
  "Move what the cells of MONITOR of WM hold to those of HOST, a connected one, each keeping
a record of it. A cell with nothing changes nothing, and its record goes at once
\(DROP-SETTLED-DEBTS)."
  (setf (monitor-host monitor) host)
  (dolist (context (all-contexts wm))
    (let* ((going (context-cell context monitor))
           (to (context-cell context host))
           (had (cell-contents going)))
      (store-contents to (displace had (monitor-id monitor)
                                   (cell-contents to) (monitor-id host)))
      (setf (cell-displacement going)
            (displacement (contents-tree had) (contents-floating had)))
      (store-contents going (multiple-value-call #'contents
                              (without-windows (contents-tree had) (contents-floating had)
                                               (contents-leaves had))))
      (move-occurrences wm going to))))

;;; 4. What is no longer needed

(defun drop-settled-debts (wm)
  "Drop each displacement of a monitor that has no host; then what the cells of WM owe to no
display with a displacement left (SETTLED-GUESTS), each tree with the root it has then
(SETTLED-ROOT); then each displacement nothing is owed to, its monitor or one hosted through
it."
  (dolist (context (all-contexts wm))
    (loop for (monitor . cell) in (context-cells context)
          unless (monitor-host monitor)
            do (setf (cell-displacement cell) nil))
    (flet ((displaced-p (id)
             (let ((monitor (monitor-by-id wm id)))
               (and monitor (cell-displacement (context-cell context monitor)))))
           (creditors (cell)
             (loop for guest in (cell-guests cell)
                   append (loop for id in (guest-owed-to guest)
                                append (hosts-from (monitor-by-id wm id))))))
      (loop for (monitor . cell) in (context-cells context)
            for guests = (settled-guests (cell-contents cell) (monitor-id monitor) #'displaced-p)
            for tree = (settled-root (cell-tree cell) guests)
            do (setf (cell-guests cell) guests)
               ;; an edit ends a cell's following of the default rule
               (unless (eq tree (cell-tree cell))
                 (edit-tree cell (constantly tree))))
      (loop with owed = (mapcan #'creditors (cells-of context))
            for (monitor . cell) in (context-cells context)
            unless (member monitor owed)
              do (setf (cell-displacement cell) nil)))))

(defun monitor-needed-p (wm monitor)
  "True when WM must still know MONITOR: it has a description, by which its display is known
again on any socket, empty or not; or it is connected, holds a context or anything in a cell,
was used last, or something names it."
  (or (monitor-description monitor)
      (monitor-output monitor)
      (monitor-held-context monitor)
      (eq monitor (first (wm-monitors wm)))
      (member monitor (wm-monitors wm) :key #'monitor-host)
      (member monitor (wm-window-claims wm) :key #'window-claim-monitor)
      (loop for context in (all-contexts wm)
            for cell = (context-cell context monitor)
              thereis (or (cell-displacement cell) (contents-leaves (cell-contents cell))))
      (loop for cell in (wm-cells wm)
              thereis (member (monitor-id monitor) (tree-embeds (cell-tree cell))
                              :key #'embed-monitor-id :test #'equal))))

(defun forget-monitor (wm monitor)
  "Take MONITOR out of WM, and its cells out of every context and every seat's memory."
  (forget-cells wm (loop for context in (all-contexts wm)
                         collect (context-cell context monitor)))
  (dolist (context (all-contexts wm))
    (setf (context-cells context) (remove monitor (context-cells context) :key #'car))
    (when (eq monitor (context-last-monitor context))
      (setf (context-last-monitor context) nil)))
  (setf (wm-monitors wm) (remove monitor (wm-monitors wm))))

(defun forget-unneeded-monitors (wm)
  "Forget WM's monitors that nothing needs, until none is left: one may have been all that
needed another. None while it is not known which display each output is: one of them may
be that monitor's."
  (when (displays-known-p wm)
    (loop for monitor = (find-if-not (lambda (monitor) (monitor-needed-p wm monitor))
                                     (wm-monitors wm))
          while monitor
          do (forget-monitor wm monitor))))

;;; 5. The keyboard

(defun settle-primary-seat (wm changed-p)
  "Have WM's primary seat give up the cell it last took the focus in when that is not on the
focused monitor. When a display came or went, CHANGED-P, and the base there has no window for
the keyboard (FALLBACK-FOCUS), the seat takes the cell of the one it used last of those in
sight, such as a pin (MONITOR-FOCUS). The order of use is not written."
  (let ((seat (primary-seat wm))
        (monitor (focused-monitor wm)))
    (when (and seat (displays-known-p wm))
      (forget-active-cell seat (lambda (cell) (not (eq (cell-monitor wm cell) monitor))))
      (when (and changed-p (not (keyboard-focus seat wm)) (not (fallback-focus seat wm)))
        (multiple-value-bind (window cell) (monitor-focus seat monitor wm)
          (when window
            ;; no WM given: with one the order of use is written
            (setf (seat-stored-cell seat nil) cell)))))))

;;; The whole

(defun settle-monitors (wm)
  "Make WM's monitors and what their cells hold agree with its outputs, in one unit:

1. a monitor whose output went has none, and each output river has identified and sized gets
   the monitor it is, or one for a display that is none of them (MATCH-OUTPUTS);
2. a monitor that is connected again takes back what its cells had;
3. one that is not connected gives what its cells hold to the connected one used last;
4. what no display is owed goes, and the monitors nothing needs;
5. the primary seat's keyboard leaves a cell that is not on the focused monitor, and is on a
   window in sight there when a display came or went.

3, 5 and the forgetting wait until it is known which display each output is
\(DISPLAYS-KNOWN-P). Answer true, or NIL when the unit failed: WM is then as it was, but that
no monitor has an output WM has lost, and the next run does the rest, in a sequence MANAGE
asks for (ASK-FOR-SETTLING-RETRY). A second run changes nothing."
  (flet ((settle ()
           (drop-lost-outputs wm)
           (match-outputs wm)
           (dolist (monitor (wm-monitors wm))
             (when (and (monitor-output monitor) (monitor-host monitor))
               (take-windows-back wm monitor)))
           (dolist (monitor (homeless-monitors wm))
             (displace-monitor wm monitor (preferred-monitor wm (constantly t))))
           (drop-settled-debts wm)
           (forget-unneeded-monitors wm)))
    (let ((settled-p
            (call-unit "settling the displays"
                       (lambda ()
                         ;; only a display that came or went ends a gesture
                         (let ((changed-p (or (lost-monitors wm) (new-outputs wm)
                                              (homeless-monitors wm))))
                           (if changed-p
                               (with-departures (wm) (settle))
                               (settle))
                           ;; last: a gesture that the departures end had the keyboard till then
                           (settle-primary-seat wm changed-p))
                         t))))
      ;; a unit that failed has put them back
      (drop-lost-outputs wm)
      (unless (or settled-p (wm-settling-retry wm))
        (setf (wm-settling-retry wm) :due))
      settled-p)))
