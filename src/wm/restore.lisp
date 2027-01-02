(in-package #:orrery.wm)

;;; Restore: a saved state applied at the start of a manage sequence.
;;; BUILD-RESTORE makes everything as new values and writes nothing but the
;;; minter, so a build that fails installs nothing; INSTALL-RESTORE writes what
;;; it built; SETTLE-RESTORE runs the two in order. See design § Applying a
;;; restore.

(defun resolve-rule (package-name symbol-name)
  "The rule PACKAGE-NAME and SYMBOL-NAME, strings as a saved state holds them,
names, or NIL; with (NIL NIL), *DEFAULT-RULE*. A symbol is accepted only when
it names a function: found, fbound, and neither a macro nor a special operator,
since a name that no longer names one would fail in every arrange."
  (cond ((and (null package-name) (null symbol-name))
         *default-rule*)
        ((and package-name symbol-name)
         (let* ((package (find-package package-name))
                (symbol (and package (find-symbol symbol-name package))))
           (when (and symbol
                      (fboundp symbol)
                      (not (macro-function symbol))
                      (not (special-operator-p symbol)))
             symbol)))))

(defstruct built-restore
  "What BUILD-RESTORE made, for INSTALL-RESTORE to write: the MONITORS, used last first, and
the CONTEXTS to install in saved order, the MATCHED windows as ((window . window-facts) ...)
in saved order, the FOCUS as occurrences, most recent first, the OVERLAYS, outside the
sequence: the pin (the saved one or a fresh empty one) first, then the pads in file order,
and PAD-KEYBOARD-P, whether the primary seat's keyboard was in the pad of the monitor that
will be focused."
  (monitors nil :read-only t)
  (contexts nil :read-only t)
  (matched nil :read-only t)
  (focus nil :read-only t)
  (overlays nil :read-only t)
  (pad-keyboard-p nil :read-only t))

(defun restore-index (wm)
  "A table from the identifier river gave each of WM's windows to the window:
the windows still marked new, not closed, and with an identifier, which are the
ones a saved state can match."
  (let ((index (make-hash-table :test #'equal)))
    (dolist (window (wm-windows wm) index)
      (when (and (window-new-p window)
                 (not (window-closed-p window))
                 (window-identifier window))
        (setf (gethash (window-identifier window) index) window)))))

(defun matched-windows (facts index)
  "The saved window FACTS a window in INDEX answers to, as
\((window . facts) ...), in saved order: the rest closed while no orrery ran."
  (loop for one in facts
        for window = (gethash (window-facts-identifier one) index)
        when window
          collect (cons window one)))

(defun report-unmatched-windows (count)
  "Say that COUNT of the saved windows did not come back, as one line; nothing
when every one did. Below protocol 4 this is the restore's one report."
  (when (plusp count)
    (say-guarded "restart state: ~D saved window~:P did not come back" count)))

(defun restored-layout (saved-tree saved-floating resolve-window)
  "SAVED-TREE and SAVED-FLOATING, a cell's or a displacement's, rebuilt: (values tree
floating). The tree is normalised only when its rebuild dropped a window or a rule fell
back; the floats are settled, as EDIT-FLOATING settles them. Each of the
rebuild's notes is reported."
  (multiple-value-bind (tree notes changed-p)
      (tree-from-saved saved-tree #'resolve-rule resolve-window)
    (multiple-value-bind (floating floating-notes)
        (floating-from-saved saved-floating #'resolve-rule resolve-window)
      (dolist (note (append notes floating-notes))
        (say-guarded "restart state: ~A" note))
      (values (if changed-p (normalise tree) tree)
              (remove nil (mapcar #'settled-entry floating))))))

(defun restored-cell (wm facts resolve-window)
  "The new cell FACTS, a saved state's cell-facts, describes: its tree and floating list,
its guests and its displacement (RESTORED-LAYOUT)."
  (multiple-value-bind (tree floating)
      (restored-layout (cell-facts-tree facts) (cell-facts-floating facts) resolve-window)
    (let ((cell (make-cell :minter (wm-minter wm) :tree tree :floating floating))
          (displaced (cell-facts-displacement facts)))
      (setf (cell-guests cell)
            (guests-from-saved (cell-facts-guests facts) resolve-window))
      (when displaced
        (multiple-value-bind (tree floating)
            (restored-layout (getf displaced :tree) (getf displaced :floating)
                             resolve-window)
          (setf (cell-displacement cell) (displacement tree floating))))
      cell)))

(defun built-monitor (monitors id)
  "The monitor of MONITORS, those a restore is building, whose id is ID, or NIL."
  (find id monitors :key #'monitor-id :test #'equal))

(defun build-saved-context (wm saved-context monitors resolve-window)
  "The new context SAVED-CONTEXT describes: for each of MONITORS the cell the file holds for
its id (RESTORED-CELL), and the saved id, role, ordinal (none outside the sequence), name,
policy, visited-p, floats-shown-p, style changes, extension record and last monitor."
  (let* ((role (saved-context-role saved-context))
         (context
           (make-context
            (saved-context-id saved-context)
            ;; an overlay has no place in the sequence
            (and (eq role :sequence) (saved-context-ordinal saved-context))
            (loop for monitor in monitors
                  collect (cons monitor
                                (restored-cell
                                 wm
                                 (find (monitor-id monitor)
                                       (saved-context-cells saved-context)
                                       :key #'cell-facts-monitor :test #'equal)
                                 resolve-window)))
            role)))
    (setf (context-name context) (saved-context-name saved-context)
          (context-new-window-policy context) (saved-context-policy saved-context)
          (context-visited-p context) (saved-context-visited-p saved-context)
          (context-floats-shown-p context) (saved-context-floats-shown-p saved-context)
          (context-style-changes context) (saved-context-style-changes saved-context)
          (context-extension-record context) (saved-context-attributes saved-context)
          (context-last-monitor context)
          (built-monitor monitors (context-facts-last-monitor saved-context)))
    context))

(defun restored-monitor (facts)
  "A new monitor with the id, description and connector of FACTS, monitor-facts, and no
output. What refers to a context or another monitor is set once those are built
(BIND-MONITOR)."
  (let ((monitor (make-monitor (monitor-facts-id facts))))
    (setf (monitor-description monitor) (monitor-facts-description facts)
          (monitor-connector monitor) (monitor-facts-connector facts))
    monitor))

(defun bind-monitor (monitor facts pad monitors contexts pads)
  "Give MONITOR, built from FACTS, the context it held among CONTEXTS, its host among
MONITORS and its current pad among PADS, shown or not, as PAD, honoured of FACTS's
\(RESTORED-PAD), says."
  (flet ((context-of (id among)
           (find id among :key #'context-id :test #'equal)))
    (setf (monitor-held-context monitor)
          (context-of (monitor-facts-held facts) contexts)
          (monitor-host monitor) (built-monitor monitors (monitor-facts-host facts))
          (monitor-current-pad monitor) (context-of (getf pad :id) pads)
          (monitor-pad-shown-p monitor) (getf pad :shown))))

(defun shown-among-p (window cell contexts monitors)
  "True when CELL, of one of the built contexts CONTEXTS, holds WINDOW or has an embed of
one of them that tiles it there (EMBED-HOME-AMONG). SHOWING-EMBED reads the contexts of a
WM, where these are not yet."
  (or (cell-holds-window-p cell window)
      (some (lambda (embed)
              (let ((home (embed-home-among embed contexts monitors)))
                (and home (item-in-tree (cell-tree home) window))))
            (tree-embeds (cell-tree cell)))))

(defun built-focus (saved monitors contexts resolve-window)
  "SAVED's focus, ((context-id monitor-id identifier) ...), as occurrences in the cells of
the built contexts CONTEXTS for the built MONITORS: the sequence, the pin and the pads, in
saved order. An entry naming a context or monitor that was not built, a window that did not
match, or a window that cell neither holds nor shows through an embed is dropped."
  (loop for (context-id monitor-id identifier) in (saved-state-focus saved)
        for context = (find context-id contexts :key #'context-id :test #'equal)
        for monitor = (built-monitor monitors monitor-id)
        for cell = (and context monitor (context-cell context monitor))
        for window = (funcall resolve-window identifier)
        when (and cell window (shown-among-p window cell contexts monitors))
          collect (occurrence cell window)))

(defun blank-sequence-context (wm monitors)
  "A new, blank, visited context at the head of WM's sequence, ordinal 1, with a cell for
each of MONITORS, for a saved state with none (MINTED-CONTEXT). Nothing is written."
  (let ((context (minted-context wm 1 :sequence nil monitors)))
    (setf (context-visited-p context) t)
    context))

(defun report-overlay-tiles (overlays matched)
  "Say one line for each overlay in OVERLAYS whose cells tree windows, hidden,
each window as WINDOW-LABEL then its restored id from MATCHED,
\((window . facts) ...); nothing when they tree none. The pin's line names
the overlay as OVERLAY-DESCRIPTION does. It neither moves nor refuses them."
  (dolist (overlay overlays)
    (let ((windows (remove-duplicates (loop for cell in (cells-of overlay)
                                            append (tree-windows (cell-tree cell)))
                                      :test #'eq :from-end t)))
      (when windows
        (let ((tiles (loop for window in windows
                           for facts = (cdr (assoc window matched :test #'eq))
                           collect (format nil "~A (~A)"
                                           (window-label window)
                                           (window-facts-id facts)))))
          (say-guarded "restart state: ~A holds ~D tile~:P, hidden: ~{~A~^, ~}"
                       (overlay-description overlay)
                       (length windows) tiles))))))

(defun build-restore (wm saved)
  "Build what SAVED, a saved state, asks of WM, as a built-restore: its monitors, its
contexts with a cell for each of them, the windows it matched by identifier, its focus as
occurrences in the sequence, the pin and the pads, and its overlays: the pin, the saved one
or a fresh, empty one from WM's minter, then the pads in file order. SAVED's contexts are
split by PARTITIONED-CONTEXTS, whose notes are reported, and a file with no sequence context
gets a blank, visited one. A reference that leads nowhere costs only itself: an id that
names nothing built is NIL, such an embed is dropped (DROP-HOMELESS-EMBEDS), and such a pad
with a note (RESTORED-PAD); a guest goes when the displays settle. Never NIL: it signals
instead, and writes nothing but the minter, so a build that fails installs nothing. Says as
it builds which rules fell back, once how many saved windows did not come back, and once per
overlay which windows it holds hidden."
  (let* ((index (restore-index wm))
         (resolve-window (lambda (identifier) (gethash identifier index)))
         (facts (saved-state-windows saved))
         (matched (matched-windows facts index)))
    (report-unmatched-windows (- (length facts) (length matched)))
    (multiple-value-bind (sequence pin pads partition-notes)
        (partitioned-contexts (saved-state-contexts saved))
      (dolist (note partition-notes)
        (say-guarded "restart state: ~A" note))
      ;; minted in this order: the sequence, the saved pin, the pads, then a
      ;; blank base when there is no sequence, then a fresh pin when there is
      ;; none
      (let* ((monitor-facts (saved-state-monitors saved))
             (monitors (mapcar #'restored-monitor monitor-facts)))
        (flet ((build (saved-context)
                 (build-saved-context wm saved-context monitors resolve-window)))
          (let* ((built-sequence (mapcar #'build sequence))
                 (built-pin (and pin (build pin)))
                 (built-pads (mapcar #'build pads))
                 (contexts (or built-sequence
                               (list (blank-sequence-context wm monitors))))
                 (overlays (cons (or built-pin
                                     (make-overlay-context wm :pinned monitors))
                                 built-pads)))
            (loop for monitor in monitors
                  for one in monitor-facts
                  do (multiple-value-bind (pad note)
                         (restored-pad (monitor-facts-pad one) pads)
                       (when note
                         (say-guarded "restart state: ~A" note))
                       (bind-monitor monitor one pad monitors contexts built-pads)))
            (drop-homeless-embeds (append contexts overlays) monitors)
            (report-overlay-tiles overlays matched)
            (make-built-restore
             :monitors monitors
             :contexts contexts
             :matched matched
             :focus (built-focus saved monitors (append contexts overlays)
                                 resolve-window)
             :overlays overlays
             ;; none of them has an output yet, so this is who will be focused
             :pad-keyboard-p
             (getf (monitor-facts-pad
                    (focused-among monitor-facts :connected-p (constantly nil)
                                                 :host #'monitor-facts-host))
                   :keyboard))))))))

(defun resume-pad-focus (wm seat)
  "Return SEAT's keyboard to the focused monitor's shown pad, leaving its history as restored;
change nothing when no pad is shown or SEAT has no focus there (DEC-296). The order of use
stays the file's: the display used last may be away."
  (let* ((pad (shown-pad wm))
         (cell (and pad (context-cell pad (focused-monitor wm)))))
    (when (and cell (seat-focus seat cell wm))
      ;; no WM given: with one the order of use is written
      (setf (seat-stored-cell seat nil) cell))))

(defun install-restore (wm built)
  "Write BUILT, a built-restore, into WM, in the design's steps 5 to 10 (design
§ Applying a restore): window facts, contexts, the current pad, the primary
seat's history and keyboard and every live seat's sent focus, the matched
windows' new marks, their greeting, and a quiet adoption. A matched window is
never placed. Not wrapped in a handler: anything that leaves it unreturned
leaves the restore :APPLYING for the rest of the process."
  (let ((matched (built-restore-matched built)))
    ;; 5. each matched window takes back its id, remembered box, attributes and the two
    ;; client zoom requests, and its size unless river has said one: river says
    ;; none for a window that is not shown. Whether it is minimised is the saved
    ;; state's to say. The process before proposed it a size.
    (loop for (window . facts) in matched
          do (restore-window-id window (window-facts-id facts))
             (setf (window-remembered-box window) (window-facts-box facts)
                   (window-attributes window) (window-facts-attributes facts)
                   (window-fullscreen-requested-p window)
                   (window-facts-fullscreen-requested-p facts)
                   (window-maximize-requested-p window)
                   (window-facts-maximize-requested-p facts)
                   (window-minimize-requested-p window) nil
                   (window-proposed-p window) t)
             (when (zerop (window-width window))
               (setf (window-width window) (window-facts-width facts)
                     (window-height window) (window-facts-height facts))))
    ;; 6. the built monitors and contexts replace the constructed ones, which hold
    ;; nothing: nothing has been adopted. The overlays are the pin, the saved one or a
    ;; fresh, empty one when the file had none, then the pads. Each monitor's current pad
    ;; and whether it is shown are the saved ones, written directly: no window is adopted
    ;; yet, so there is no departure to settle (DEC-295). No pad has a summoner, and
    ;; claims made during the hold are dropped.
    (setf (wm-monitors wm) (built-restore-monitors built)
          (wm-contexts wm) (built-restore-contexts built)
          (wm-overlays wm) (built-restore-overlays built))
    (drop-window-claims wm)
    ;; 7. the primary seat's history is the mapped focus, and its keyboard goes
    ;; back to the shown pad when it was there; with no live seat the mapped
    ;; focus is discarded. Every live seat's sent focus then names no
    ;; window and is not NIL, so SEND-FOCUS states the restored focus, or
    ;; clears it when there is none.
    (let ((primary (primary-seat wm)))
      (when primary
        (replace-stored-history primary (built-restore-focus built))
        (when (built-restore-pad-keyboard-p built)
          (resume-pad-focus wm primary))))
    (dolist (seat (live-seats wm))
      (setf (seat-sent-focus seat) :restored))
    ;; 8. a matched window is no longer new: no later step may place it.
    (dolist (entry matched)
      (setf (window-new-p (car entry)) nil))
    ;; 9. greet each matched window: the arrangement is installed already, so
    ;; a greeting that fails is contained and reported.
    (dolist (entry matched)
      (call-contained "restart state: greeting a restored window"
                      (lambda () (greet-window (car entry)))))
    ;; 10. the windows still marked new opened while no orrery ran: place them
    ;; without taking the restored focus.
    (setf (wm-quiet-adoption-p wm) t)))

(defun settle-restore (wm)
  "Apply the restore WM is owed, when it owes one and may: the slot holds a
saved state, the hold is off, and WM is not stopping. Runs BUILD-RESTORE, whose
RESTART-STATE-FAULT calls WM's on-restore-failed and is reported, and then
INSTALL-RESTORE; SETTLE-RESTORE sets WM-RESTORED-P once INSTALL-RESTORE has
returned. The slot says :APPLYING from before the build until the outcome is
committed, so an interrupted restore (an interrupt, a nonlocal exit, an install
that does not return) is never retried, leaves WM-RESTORED-P false, and nothing
is published in the meantime (see RESTORE-UNSETTLED-P)."
  (let ((saved (wm-pending-restore wm)))
    ;; NIL: nothing to apply. :APPLYING: interrupted earlier; never again.
    (when (and (typep saved 'saved-state)
               (not (wm-held-p wm))
               (not (wm-stopping wm)))
      (setf (wm-pending-restore wm) :applying)
      (handler-case (build-restore wm saved)
        (restart-state-fault (condition)
          ;; the saver sets its mark first: it learns of the failure before
          ;; any publish can happen
          (let ((mark (wm-on-restore-failed wm)))
            (when mark (funcall mark)))
          (setf (wm-pending-restore wm) nil)
          ;; then the report, after the slot is clear
          (report-contained :contained "restart state: restoring the saved state"
                            condition nil))
        (:no-error (built)
          ;; runs after the handler is gone: the install is outside it
          (install-restore wm built)
          (setf (wm-restored-p wm) t
                (wm-pending-restore wm) nil))))))

(defun release-restore (wm)
  "The mailbox item main posts once the init file has loaded: clear the hold,
give *DEFAULT-RULE* to the roots made with the WM and not edited since, apply
the restore WM owes, and settle the displays (SETTLE-MONITORS). Does nothing
once a stop was requested. The items queued before it ran against the old state;
those after it, and this sequence's later steps, see the restored one, its
displays matched."
  (unless (wm-stopping wm)
    (setf (wm-held-p wm) nil)
    ;; contained: a default that is no rule must not hold up the restore
    (call-contained "giving the first contexts the default rule"
                    (lambda () (mapc #'take-default-rule (wm-cells wm))))
    (settle-restore wm)
    (settle-monitors wm)))

;;; The publish point: MANAGE's cleanup hands the state subscribers what the
;;; sequence left, when that differs from what they were given last. The whole
;;; publish runs guarded, since a condition from a cleanup would replace the one
;;; unwinding the sequence, and it walks no data by recursion, since it can run
;;; after the stack was exhausted. See design § The publish point.

(defun restore-unsettled-p (wm)
  "True while WM's restore is unsettled: the hold is on, or a restore is still
pending, :APPLYING included. Nothing is published then: the state before a
restore is not real state (DEC-202)."
  (or (wm-held-p wm) (wm-pending-restore wm)))

(defun add-state-subscriber (wm function)
  "Make FUNCTION a state subscriber of WM, called after those added before it;
return FUNCTION. When WM has published a state already, call FUNCTION at once
with NIL and that state, so a subscriber added after the first publish need not
wait for a change. Runs on the WM thread, like every reader of WM state."
  (setf (wm-state-subscribers wm)
        (append (wm-state-subscribers wm) (list function)))
  (let ((last (wm-published-state wm)))
    (when last
      (call-contained "a state subscriber"
                      (lambda () (funcall function nil last)))))
  function)

(defun remove-state-subscriber (wm function)
  "Remove FUNCTION, compared with EQ, from WM's state subscribers; return
FUNCTION. A function WM does not have changes nothing. Runs on the WM thread."
  (setf (wm-state-subscribers wm)
        (remove function (wm-state-subscribers wm) :test #'eq))
  function)

(defun state-windows (wm)
  "The windows snapshot WM holds now, as ((window . live-window-facts) ...): the
saved facts of each window river has identified and not closed, with its title,
app id, whether it is pending a hold, its
classifications and their sources, and the output that shows it (WINDOW-OUTPUTS), a window
still marked new being listed only when a cell holds it."
  (loop with outputs = (window-outputs wm)
        for window in (wm-windows wm)
        when (and (not (window-closed-p window))
                  (window-identifier window)
                  (or (not (window-new-p window))
                      ;; only a window still marked new pays
                      ;; for the lookup
                      (window-contexts wm window)))
          collect (multiple-value-bind (width height) (window-size window)
                    (multiple-value-bind (classifications sources)
                        (window-classifications wm window)
                      (cons window
                            (make-live-window-facts
                             :identifier (window-identifier window)
                             :id (window-id window)
                             :box (window-remembered-box window)
                             :attributes (window-attributes window)
                             :fullscreen-requested-p
                             (window-fullscreen-requested-p window)
                             :maximize-requested-p
                             (window-maximize-requested-p window)
                             :title (window-title window)
                             :app-id (window-app-id window)
                             :pid (window-pid window)
                             :width width
                             :height height
                             :pending-hold-p (pending-hold-p wm window)
                             :classifications classifications
                             :classification-sources sources
                             :output (gethash window outputs)))))))

(defun state-keyboard (wm windows)
  "Who has the keyboard of WM's primary seat, as KEYBOARD-FACT gives it for
WINDOWS, the snapshot's: from the seat's KEYBOARD-WINDOW and layer focus, the
lock, and the context of the cell KEYBOARD-FOCUS answers. Without a seat there is
no window or context. The window may not be the one orrery wants, when the sequence
ended before SEND-FOCUS. The context is then the first that holds the window, the
current one if it does, or NIL."
  (let ((seat (primary-seat wm)))
    (multiple-value-bind (focus cell) (keyboard-focus seat wm)
      (let* ((fact (keyboard-fact (and seat (seat-keyboard-window seat))
                                  (and cell (context-id (cell-context wm cell)))
                                  windows
                                  :locked-p (wm-locked-p wm)
                                  :layer-focus (and seat (seat-layer-focus seat))))
             (window (getf fact :window)))
        (when (and window (not (eq window focus)))
          (let* ((holders (window-contexts wm window))
                 (current (current-context wm))
                 (context (if (member current holders) current (first holders))))
            (setf (getf fact :context) (and context (context-id context)))))
        fact))))

(defun state-focused-container (wm)
  "The CONTAINER-FACT of the container that directly holds the focus of WM's primary seat,
in the tree where it is stored: an embed's window has its home's. NIL without a focus, and
for a float in no container. BAR-ICON reads the same container from a plan."
  (multiple-value-bind (focus cell) (keyboard-focus (primary-seat wm) wm)
    (let ((container (and focus
                          (second (lineage (cell-holding-tree cell focus wm) focus)))))
      (and container (container-fact container)))))

(defun state-keymap (wm)
  "The keymap WM's primary seat is in, as KEYMAP-FACT gives it."
  (let* ((seat (primary-seat wm))
         (name (and seat (seat-keymap seat))))
    (keymap-fact name
                 :mode (and seat (seat-mode-keymap seat))
                 :cancel-keys *cancel-keys*
                 :documentation (and name (documentation name 'variable)))))

(defun state-run (wm)
  "The run fact of WM: (:started INSTANT :restored BOOLEAN :river-session
STRING-or-NIL :config-loaded INSTANT-or-NIL)."
  (list :started (wm-started wm)
        :restored (wm-restored-p wm)
        :river-session (wm-river-session wm)
        :config-loaded (wm-config-loaded wm)))

(defun state-monitor (wm monitor)
  "The live-monitor a snapshot holds for MONITOR of WM: its saved facts, its pad saying
:KEYBOARD true when the primary seat's stored cell is the pad's cell for MONITOR, the rect
it is drawn in (MONITOR-RECT) and whether it has an output of its own."
  (let ((held (monitor-held-context monitor))
        (host (monitor-host monitor))
        (pad (monitor-current-pad monitor)))
    (make-live-monitor
     :id (monitor-id monitor)
     :description (monitor-description monitor)
     :connector (monitor-connector monitor)
     :held (and held (context-id held))
     :host (and host (monitor-id host))
     :pad (and pad
               (list :id (context-id pad)
                     :shown (monitor-pad-shown-p monitor)
                     ;; not the history's head, which a close can leave in
                     ;; another cell than the keyboard (DEC-296)
                     :keyboard (eq (context-cell pad monitor)
                                   (seat-stored-cell (primary-seat wm)))))
     :rect (monitor-rect monitor)
     :connected-p (and (monitor-output monitor) t))))

(defun state-snapshot (wm)
  "The state WM holds now, as a snapshot: one live context per context in WM's
order, the sequence then the overlays, each with its role and ordinal (0 for an
overlay) and a cell-facts for each of its cells (CELLS-OF order), the trees and floating
lists, guests and displacements by reference; a live-monitor for each monitor, used last
first, with its current pad, shown or not, and whether the primary seat's keyboard is in
that pad's cell there; the saved facts of
each window river has identified and not closed, with its title, app id and
whether it is pending a hold, a window still marked new being listed only when a
cell holds it; the primary seat's stored history, each occurrence's cell
replaced by its context's and its monitor's ids; the keyboard fact of the primary seat
among those windows, its focused container, its keymap fact and its idleness; and the run fact.
It walks lists, and no data by recursion: it runs in PUBLISH-STATE (design § The
publish point)."
  (let ((windows (state-windows wm)))
    (make-snapshot
     :contexts (loop for context in (all-contexts wm)
                     collect (make-live-context
                              :id (context-id context)
                              :role (context-role context)
                              :ordinal (or (context-ordinal context) 0)
                              :name (context-name context)
                              :policy (context-new-window-policy context)
                              :visited-p (context-visited-p context)
                              :floats-shown-p (context-floats-shown-p context)
                              :style-changes (context-style-changes context)
                              :attributes (context-extension-record context)
                              :last-monitor (let ((last (context-last-monitor context)))
                                              (and last (monitor-id last)))
                              :cells (loop for (each . cell) in (context-cells context)
                                           collect (make-cell-facts
                                                    :monitor (monitor-id each)
                                                    :tree (cell-tree cell)
                                                    :floating (cell-floating cell)
                                                    :guests (cell-guests cell)
                                                    :displacement (cell-displacement cell)))))
     :windows windows
     :focus (loop for occurrence in (seat-stored-history (primary-seat wm))
                  for cell = (occurrence-cell occurrence)
                  for context = (cell-context wm cell)
                  when context
                    collect (list (context-id context)
                                  (monitor-id (cell-monitor wm cell))
                                  (occurrence-window occurrence)))
     :monitors (mapcar (lambda (monitor) (state-monitor wm monitor)) (wm-monitors wm))
     :keyboard (state-keyboard wm windows)
     :focused-container (state-focused-container wm)
     :keymap (state-keymap wm)
     :idleness (let ((seat (primary-seat wm))) (and seat (seat-idleness seat)))
     :run (state-run wm))))

(defvar *linger-margin* 15000
  "Milliseconds within which a return to the focus, or to the current context,
left just before continues its linger: the feed's since stays the earlier one
\(see NEXT-LINGER).")

(defun publish-state (wm)
  "Hand WM's state subscribers the old and the new snapshot, in the order they
were added, when the state differs from the last one published; store the new
one first, stamped with its lingers (STAMP-LINGERS) and the winner of the actors
noted (WINNING-ACTOR), which are forgotten whether it publishes or not. Does
nothing else while the restore is unsettled. Signals nothing: the whole publish, and each subscriber,
runs in CALL-CONTAINED, since it runs in MANAGE's cleanup, where a condition
would replace the one unwinding the sequence."
  (call-contained
   "publishing state"
   (lambda ()
     (let ((actor (winning-actor (shiftf (wm-actors wm) '()))))
       (unless (restore-unsettled-p wm)
         (let ((old (wm-published-state wm))
               (new (state-snapshot wm)))
           (unless (and old (snapshot-equal old new))
             (setf new (snapshot-with
                        (stamp-lingers old new (clock-instant) *linger-margin*)
                        :actor actor)
                   (wm-published-state wm) new)
             (dolist (subscriber (wm-state-subscribers wm))
               (call-contained "a state subscriber"
                               (lambda () (funcall subscriber old new)))))))))))
