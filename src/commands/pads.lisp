;;;; The pad commands (SL-030, DEC-289): the definitions a user's config gives
;;;; its named scratchpads, and the commands that send and carry to, show, hide and
;;;; toggle one. A pad's name is a context name, and a pad is a context outside
;;;; the sequence. See design § Commands.

(in-package #:orrery.commands)

(defvar *default-pad-box* '(1/5 1/5 3/5 3/5)
  "Where a pad's window floats when its definition gives no box: (x y width
height), fractions of the padded area. Read at launch, so a definition without
a box follows a change to it.")

(defvar *pads* '()
  "The pad definitions made with DEFINE-PAD, oldest first, one per pad name.
Empty until a config makes one; the pad commands read it, and only a pad with a
definition launches. Tests bind their own rather than read this (STD-001).")

(defstruct pad-definition
  "What the pad primitives do not know about a pad (DEC-279, DEC-287): its NAME,
a context name; MATCH, (window) -> true for the pad's window; BOX, where that
window floats as fractions of the padded area, NIL meaning *DEFAULT-PAD-BOX*,
read at launch; SPAWN, () -> anything, which launches the application; and TRAVELS,
true when the pad follows the display that summons it (DEC-526)."
  name                                  ; the pad's name: a context name
  match                                 ; (window) -> true for the pad's window
  box                                   ; its float's box; NIL: the default
  spawn                                 ; () -> anything: launch the application
  travels)                              ; true: it comes to the display that summons it

(defun define-pad* (name &key app-id match box command spawn (travels t))
  "Replace the definition of the pad NAME in *PADS* with one built from APP-ID,
MATCH, BOX, COMMAND, SPAWN and TRAVELS; return NAME. MATCH defaults to WINDOW-OF-APP-P
of APP-ID, a string or a list of them, BOX to *DEFAULT-PAD-BOX* read at launch,
and SPAWN to calling ORRERY.SESSION:SPAWN with COMMAND. Signals, changing nothing, when the
definition could neither claim a window (neither APP-ID nor MATCH) nor launch
one (neither COMMAND nor SPAWN). The work of DEFINE-PAD, which passes what the
config gave, unevaluated."
  (unless (or app-id match)
    (error "orrery: a pad definition needs :app-id or :match to claim its window: ~S."
           name))
  (unless (or command spawn)
    (error "orrery: a pad definition needs :command or :spawn to launch: ~S."
           name))
  (let ((definition
          (make-pad-definition
           :name name
           :match (or match
                      (lambda (window) (window-of-app-p window app-id)))
           :box box
           :spawn (or spawn (lambda () (spawn command)))
           :travels travels)))
    (setf *pads* (append (remove name *pads* :key #'pad-definition-name
                                     :test #'equal)
                         (list definition)))
    name))

(defmacro define-pad (name &key app-id match box command spawn (travels t))
  "Define NAME as a pad, replacing any definition it had: a context name, a
window the definition matches and spawns, where it floats, and the command that
launches its application. Returns NAME.

APP-ID is a string or a list of them: the pad's window has one of them as its
app id, ignoring case. MATCH, (window) -> true for the pad's window, replaces
that test; BOX, (x y width height) as fractions of the padded area, defaults to
*DEFAULT-PAD-BOX* (read at launch); SPAWN, () -> anything, to (SPAWN COMMAND).
TRAVELS, true by default, is for one application's window: summoned on a display, the
pad brings its windows there from every other. With TRAVELS false each display shows its
own, and launches its own.

  (define-pad \"term\" :command \"foot --app-id pad-term\" :app-id \"pad-term\")
  (define-pad \"music\" :command \"spotify\" :app-id \"spotify\"
              :box '(1/8 1/8 3/4 3/4))
  (define-pad \"passwords\" :command \"1password\"
              :app-id '(\"1password\" \"com.onepassword.OnePassword\"))

The commands are unbound by default; a config binds a call:

  (bind \"Super+t\" '(toggle-show-pad \"term\"))"
  `(define-pad* ,name :app-id ,app-id :match ,match :box ,box
                      :command ,command :spawn ,spawn :travels ,travels))

;;; What the commands share: a definition found by name, the box it launches at,
;;; whether a pad travels or is empty, one launch, and one send of the selection.

(defun find-pad-definition (name)
  "The definition of the pad NAME in *PADS*, or NIL."
  (find name *pads* :key #'pad-definition-name :test #'equal))

(defun pad-box (definition)
  "Where DEFINITION's window floats: its BOX, or *DEFAULT-PAD-BOX* read now."
  (or (pad-definition-box definition) *default-pad-box*))

(defun pad-travels-p (name)
  "True when the pad NAME travels: it has a definition, and that says so."
  (when-let ((definition (find-pad-definition name)))
    (pad-definition-travels definition)))

(defun entry-cell (context &optional (from (focused-monitor)))
  "The cell of CONTEXT that a move into it enters: for a pad that travels its cell where
the pad is (PAD-MONITOR), else its landing cell for the monitor FROM (LANDING-CELL)."
  (if (and (pad-context-p *wm* context) (pad-travels-p (context-name context)))
      (context-cell context (pad-monitor context *wm*))
      (landing-cell *wm* context from)))

(defun pad-claim-key (pad monitor)
  "The key of the claim for PAD's window, summoned on MONITOR: PAD when it travels, so
there is one whichever display summons it, else PAD and MONITOR."
  (if (pad-travels-p (context-name pad))
      pad
      (list pad monitor)))

(defun pad-empty-p (pad)
  "True when PAD's cell for the focused monitor holds no window ATTACHABLE-P allows:
nothing that a launch into the pad would disturb."
  (notany (lambda (window) (attachable-p *wm* window))
          (cell-windows (context-cell pad (focused-monitor)))))

(defun launch-into-pad (pad definition)
  "Launch DEFINITION's application into PAD, unless a claim already waits for its window
\(PAD-CLAIM-KEY): claim the next window DEFINITION matches for PAD's cell on the focused
monitor, at its box, with PAD-ARRIVAL as the callback, then call the spawn function. A
spawn that unwinds abnormally drops its own claim and lets the condition out, so the next
show launches again (DEC-287)."
  (let* ((monitor (focused-monitor))
         (key (pad-claim-key pad monitor)))
    (unless (window-claim-pending-p key)
      (let ((claim (add-window-claim key (pad-definition-match definition) pad
                                     :monitor monitor
                                     :box (pad-box definition)
                                     :callback (let ((wm *wm*))
                                                 (lambda (window)
                                                   (pad-arrival pad window wm)))))
            (completed nil))
        (unwind-protect
             (progn (funcall (pad-definition-spawn definition))
                    (setf completed t))
          (unless completed
            (when (eq (window-claim-by-key key) claim)
              (remove-window-claim key))))))))

(defun send-selection-to-pad (name command)
  "Send the selection (MOVABLE-RUN) into the pad NAME, made when there is none, and say
what happened as COMMAND. It goes to the pad's ENTRY-CELL. The outcome, what arrived and the
pad; NIL after a refusal, which makes no pad, and without a selection."
  (when-let ((items (movable-run)))
    (let ((source (focus-holder)))
      ;; asked before ENSURE-PAD, so a refusal makes no pad
      (when (check-pad-name *wm* name)
        (let* ((made (find-context *wm* name))
               (cell (and made (entry-cell made))))
          (when (check-sendable items source cell)
            (let ((pad (ensure-pad name)))
              (multiple-value-bind (outcome arrived)
                  (send-to-overlay items source (or cell (entry-cell pad)))
                (warn-move-outcome outcome command (items-windows items) arrived
                                   (format nil "pad ~S" name) "detached")
                (values outcome arrived pad)))))))))

;;; The commands. Each is unbound by default; a config binds a call:
;;; (bind "Super+t" '(toggle-show-pad "term")).

(defcommand send-to-pad ((name string))
  "Send the selection into the pad NAME as one float, making the pad when there is
none: tiles float first, as `toggle-floating` floats them, and a floating container
goes whole, in its box. A pad that travels takes it where the pad is (PAD-MONITOR), any
other on the focused display.

It is the run, else the outlined container, else the focused window. Says what moved,
or that the pad held it already, and answers :moved, :detached or :unchanged, or NIL
after a refusal; never shows or hides a pad (DEC-282). Unbound by default: bind a call,
\(bind \"Super+n\" '(send-to-pad \"notes\"))."
  (values (send-selection-to-pad name "send-to-pad")))

(defcommand carry-to-pad ((name string))
  "Send the selection into the pad NAME, as `send-to-pad` does, then show the pad on the
focused display, brought there when it travels; the user follows, the keyboard on the
window it was on and a container still selected (DEC-395). Nothing is shown after a
refusal, or when the selection is in that pad already. Answers what `send-to-pad` does.
Unbound by default: bind a call,
\(bind \"Super+Shift+n\" '(carry-to-pad \"notes\"))."
  (let ((focus (focused-window)))
    (multiple-value-bind (outcome arrived pad)
        (send-selection-to-pad name "carry-to-pad")
      (when (member outcome '(:moved :detached))
        (summon-pad pad (current-seat) *wm* focus nil (pad-travels-p name))
        ;; after the summon: a change of focus ends a selection
        (select-arrived (and (eq outcome :moved) (item-windows arrived)) focus
                        (context-cell pad (focused-monitor))))
      outcome)))

(defcommand show-pad ((name string))
  "Show the pad NAME for the current seat on the focused display, making the pad when
there is none; a pad that travels brings its windows there.
When the pad is empty and has a definition, also launch into it: its claim takes
the next window the definition matches, at its box, and its spawn function
starts the application. A definition whose box is not a box is refused before
anything changes. Unbound by default: bind a call,
\(bind \"Super+t\" '(show-pad \"term\"))."
  (let* ((definition (find-pad-definition name))
         (problem (and definition
                       (let ((box (pad-box definition)))
                         (if box (box-problem box) "no box was given")))))
    (if problem
        (refuse "orrery: pad ~S cannot be shown: its box is a problem: ~A."
                name problem)
        (let ((pad (ensure-pad name)))
          (when pad
            (summon-pad pad (current-seat) *wm* nil nil (pad-travels-p name))
            (when (and definition (pad-empty-p pad))
              (launch-into-pad pad definition))
            pad)))))

(defcommand hide-pad ()
  "Hide the shown pad, keeping it current; send no close request, and close
nothing. Nothing when no pad is shown. Unbound by default."
  (hide-tier :pad))

(defun pad-relaunchable-p (pad)
  "True when PAD is empty, has a definition and has no claim pending. The caller
checks that PAD is the shown pad named, so one press of the toggle retries its
launch instead of hiding it."
  (and (pad-empty-p pad)
       (find-pad-definition (context-name pad))
       (not (window-claim-pending-p (pad-claim-key pad (focused-monitor))))))

(defcommand toggle-show-pad ((name string))
  "Hide the shown pad when it is NAME, otherwise show the pad NAME, which
replaces any other shown pad: shown if hidden, hidden if shown. When NAME is
the shown pad, empty, defined and with no claim pending, show it instead of
hiding it, retrying the launch (DEC-287). Unbound by default: bind a call,
\(bind \"Super+t\" '(toggle-show-pad \"term\"))."
  (let ((shown (shown-pad)))
    (if (and shown
             (eq (find-context *wm* name) shown)
             (not (pad-relaunchable-p shown)))
        (hide-pad)
        (show-pad name))))

;;; The pads query (IMP-208): what a picker offers as a pad to send to.

(defun pad-item (name pad)
  "The pad NAME as a plist for the PADS query; PAD is its context, NIL until it is
made."
  (list :name name
        :id (and pad (context-id pad))
        :defined (and (find-pad-definition name) t)
        :shown (and pad (eq pad (shown-pad)))
        :windows (and pad (mapcar #'window-id (context-windows pad)))))

(defquery pads ()
  "Every pad: each one defined (DEFINE-PAD), in the order defined, then each one
made without a definition. Its name, its id (null until it is made), whether it
has a definition, whether the focused display shows it, and the ids of the windows
in its cells."
  (:fields (name :string) (id :id) (defined :boolean) (shown :boolean)
           (windows :ids))
  (:line name defined shown id)
  (let ((made (wm-pads *wm*)))
    (mapcar (lambda (name)
              (pad-item name (find name made :key #'context-name :test #'equal)))
            (remove-duplicates (append (mapcar #'pad-definition-name *pads*)
                                       (mapcar #'context-name made))
                               :test #'equal :from-end t))))
