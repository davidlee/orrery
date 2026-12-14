;;;; The pad commands (SL-030, DEC-289): the definitions a user's config gives
;;;; its named scratchpads, and the four commands that send to, show, hide and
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
read at launch; and SPAWN, () -> anything, which launches the application."
  name                                  ; the pad's name: a context name
  match                                 ; (window) -> true for the pad's window
  box                                   ; its float's box; NIL: the default
  spawn)                                ; () -> anything: launch the application

(defun define-pad* (name &key app-id match box command spawn)
  "Replace the definition of the pad NAME in *PADS* with one built from APP-ID,
MATCH, BOX, COMMAND and SPAWN; return NAME. MATCH defaults to matching APP-ID
against a window's app id, BOX to *DEFAULT-PAD-BOX* read at launch, and SPAWN to
calling ORRERY.SESSION:SPAWN with COMMAND. Signals, changing nothing, when the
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
                      (lambda (window) (equal app-id (window-app-id window))))
           :box box
           :spawn (or spawn (lambda () (spawn command))))))
    (setf *pads* (append (remove name *pads* :key #'pad-definition-name
                                     :test #'equal)
                         (list definition)))
    name))

(defmacro define-pad (name &key app-id match box command spawn)
  "Define NAME as a pad, replacing any definition it had: a context name, a
window the definition matches and spawns, where it floats, and the command that
launches its application. Returns NAME.

MATCH, (window) -> true for the pad's window, defaults to APP-ID's equality;
BOX, (x y width height) as fractions of the padded area, to *DEFAULT-PAD-BOX*
(read at launch); SPAWN, () -> anything, to (SPAWN COMMAND).

  (define-pad \"term\" :command \"foot --app-id pad-term\" :app-id \"pad-term\")
  (define-pad \"music\" :command \"spotify\" :app-id \"spotify\"
              :box '(1/8 1/8 3/4 3/4))

The commands are unbound by default, and a key runs a function of no arguments,
so a config binds one through a closure:

  (bind \"Super+t\" (lambda () (toggle-show-pad \"term\")))"
  `(define-pad* ,name :app-id ,app-id :match ,match :box ,box
                      :command ,command :spawn ,spawn))

;;; What the commands share: a definition found by name, the box it launches at,
;;; whether a pad is empty, one launch, and one send.

(defun find-pad-definition (name)
  "The definition of the pad NAME in *PADS*, or NIL."
  (find name *pads* :key #'pad-definition-name :test #'equal))

(defun pad-box (definition)
  "Where DEFINITION's window floats: its BOX, or *DEFAULT-PAD-BOX* read now."
  (or (pad-definition-box definition) *default-pad-box*))

(defun pad-empty-p (pad)
  "True when PAD's cell holds no window ATTACHABLE-P allows: nothing that a
launch into the pad would disturb."
  (notany (lambda (window) (attachable-p *wm* window))
          (cell-windows (context-cell pad))))

(defun launch-into-pad (pad definition)
  "Launch DEFINITION's application into PAD, unless a claim under PAD already
waits for its window: claim the next window DEFINITION matches for PAD, at its
box, with PAD-ARRIVAL as the callback, then call the spawn function. A spawn
that unwinds abnormally drops its own claim and lets the condition out, so the
next show launches again (DEC-287)."
  (unless (window-claim-pending-p pad)
    (let ((claim (add-window-claim pad (pad-definition-match definition) pad
                                   (pad-box definition)
                                   :callback (let ((wm *wm*))
                                               (lambda (window)
                                                 (pad-arrival pad window wm)))))
          (completed nil))
      (unwind-protect
           (progn (funcall (pad-definition-spawn definition))
                  (setf completed t))
        (unless completed
          (when (eq (window-claim-by-key pad) claim)
            (remove-window-claim pad)))))))

(defun send-float-first-p (window source pad)
  "True when sending WINDOW, which SOURCE shows, into PAD must float it in SOURCE
first: it tiles there, and PAD is another context that does not hold it yet.
PAD NIL, a pad not yet made, holds nothing."
  (and (not (eq pad source))
       (not (floating-entry (cell-floating (context-cell source)) window))
       (or (null pad)
           (not (cell-holds-window-p (context-cell pad) window)))))

(defun send-window-to-pad (window source pad)
  "Send WINDOW, which SOURCE shows, into PAD for the current seat: float it
first when SEND-FLOAT-FIRST-P says so, then move it with the box it was lifted
with, as `pin` does. A lift that makes no box is refused before the move, so
nothing half happens (RV-164 F-4). Report :MOVED and :DETACHED as `unpin` does,
and answer MOVE-TO-CONTEXT's outcome."
  (let* ((seat (current-seat))
         (outcome
           (if (and (send-float-first-p window source pad)
                    (not (toggle-floating-in-context *wm* seat (list window)
                                                     source)))
               (refuse "orrery: window ~A could not be floated; nothing moved."
                       (window-id window))
               (move-to-context *wm* seat window pad source))))
    (let ((pad-name (context-name pad)))
      (case outcome
        (:moved
         (warn "send-to-pad: moved window ~A into pad ~S."
               (window-id window) pad-name))
        (:detached
         (warn "send-to-pad: pad ~S already held window ~A; only detached it."
               pad-name (window-id window)))))
    outcome))

;;; The commands. Each is unbound by default, and a key runs a function of no
;;; arguments, so a config binds one through a closure:
;;; (bind "Super+t" (lambda () (toggle-show-pad "term"))).

(defcommand send-to-pad ((name string))
  "Send the focused window into the pad NAME, making the pad when there is none:
float it first when it tiles in the context that shows it, then move it there
with the box it was lifted with, as `pin` does. Answers :moved, or :detached
when the pad already held the window, as `unpin` does; never shows or hides a
pad (DEC-282). Unbound by default: bind a key through a closure,
\(bind \"Super+n\" (lambda () (send-to-pad \"notes\")))."
  (let ((window (focused-window)))
    (when window
      (let ((source (showing-context window)))
        (if (or (null source) (null (attachable-p *wm* window)))
            (refuse "orrery: window ~A cannot go into a pad now; nothing moved."
                    (window-id window))
            (when (check-pad-name *wm* name)
              (let ((existing (find-context *wm* name)))
                (if (and (send-float-first-p window source existing)
                         (some #'null (lift-boxes *wm* (context-cell source)
                                                  (list window))))
                    (refuse "orrery: window ~A could not be floated; nothing moved."
                            (window-id window))
                    (let ((pad (ensure-pad name)))
                      (when pad
                        (send-window-to-pad window source pad)))))))))))

(defcommand show-pad ((name string))
  "Show the pad NAME for the current seat, making the pad when there is none.
When the pad is empty and has a definition, also launch into it: its claim takes
the next window the definition matches, at its box, and its spawn function
starts the application. A definition whose box is not a box is refused before
anything changes. Unbound by default: bind a key through a closure,
\(bind \"Super+t\" (lambda () (show-pad \"term\")))."
  (let* ((definition (find-pad-definition name))
         (problem (and definition
                       (let ((box (pad-box definition)))
                         (if box (box-problem box) "no box was given")))))
    (if problem
        (refuse "orrery: pad ~S cannot be shown: its box is a problem: ~A."
                name problem)
        (let ((pad (ensure-pad name)))
          (when pad
            (summon-pad pad (current-seat))
            (when (and definition (pad-empty-p pad))
              (launch-into-pad pad definition))
            pad)))))

(defcommand hide-pad ()
  "Hide the shown pad, keeping it current; send no close request, and close
nothing. Nothing when no pad is shown. Unbound by default: bind a key through a
closure, (bind \"Super+h\" (lambda () (hide-pad)))."
  (when (shown-pad)
    (setf (pad-shown-p) nil)))

(defun pad-relaunchable-p (pad)
  "True when PAD is empty, has a definition and has no claim pending. The caller
checks that PAD is the shown pad named, so one press of the toggle retries its
launch instead of hiding it."
  (and (pad-empty-p pad)
       (find-pad-definition (context-name pad))
       (not (window-claim-pending-p pad))))

(defcommand toggle-show-pad ((name string))
  "Hide the shown pad when it is NAME, otherwise show the pad NAME, which
replaces any other shown pad: shown if hidden, hidden if shown. When NAME is
the shown pad, empty, defined and with no claim pending, show it instead of
hiding it, retrying the launch (DEC-287). Unbound by default: bind a key
through a closure, (bind \"Super+t\" (lambda () (toggle-show-pad \"term\")))."
  (let ((shown (shown-pad)))
    (if (and shown
             (eq (find-context *wm* name) shown)
             (not (pad-relaunchable-p shown)))
        (hide-pad)
        (show-pad name))))
