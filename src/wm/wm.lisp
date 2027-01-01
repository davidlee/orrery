(in-package #:orrery.wm)

;;; WM state and the two protocol steps that act on it. Everything here runs
;;; on the WM thread; other threads reach it only through the mailbox.

(defstruct (window (:constructor make-window (proxy node &optional id)))
  "A river window and what orrery knows about it."
  (id nil :read-only t)            ; minted when river announces it;
                                   ; names it outside the tree
  proxy
  node
  (width 0 :type integer)          ; the size it actually took
  (height 0 :type integer)
  (min-width 0 :type integer)      ; the least width its client will take
  (min-height 0 :type integer)     ; and the least height, as it hinted them
  (parent nil)                     ; the window its client says it belongs to, as a
                                   ; dialog does, or nil; never one that was reaped
  (new-p t)
  (closed-p nil)
  (title nil)                      ; the last title river sent: a string or nil
  (app-id nil)                     ; the last app id river sent: a string or nil
  (pid nil)                        ; river's unreliable pid for the client: a
                                   ; positive integer, or NIL when river sent
                                   ; none or one <= 0; not saved (DEC-193)
  (fullscreen-requested-p nil)     ; the client asked to be fullscreen
  (maximize-requested-p nil)       ; the client asked to be maximised
  (minimize-requested-p nil)       ; the client asked to be minimised before it
                                   ; was placed; cleared as it is
  (informed-zoom nil)              ; what orrery last told the client
  (proposed-p nil)                 ; a size was proposed: river starts a window
                                   ; at its first
  (clipped-p nil)                  ; river holds a window clip box for it
  (attributes nil)                 ; a sorted alist of key string to a string
                                   ; or strings of them, or nil
  (remembered-box nil)             ; the box of its last float that went, a
                                   ; rect of fractions, or nil before one has
  (identifier nil))                ; river's id for the window, sent once and
                                   ; kept across a restart (design § The
                                   ; identifier)

(define-owned-slots window
  :owned (attributes remembered-box)
  :excluded ((proxy :e1) (node :e1) (identifier :e1)
             (width :e2) (height :e2) (min-width :e2) (min-height :e2)
             (parent :e2) (closed-p :e2) (title :e2) (app-id :e2) (pid :e2)
             (fullscreen-requested-p :e2) (maximize-requested-p :e2)
             (minimize-requested-p :e2)
             (informed-zoom :e3) (proposed-p :e3) (clipped-p :e3)
             (new-p :lifecycle)))

(defun remember-box (window box)
  "Have WINDOW, whose float in BOX just went, start its next float there."
  (setf (window-remembered-box window) box))

(setf (documentation 'window-id 'function)
      "The id WINDOW was given when river announced it: a name ORRERY minted,
not one the client chose."
      (documentation 'window-app-id 'function)
      "The app id river last sent for WINDOW: a name the client chose, not one
ORRERY minted."
      (documentation 'window-informed-zoom 'function)
      "What orrery last told WINDOW's client about its zoom: NIL, :MAXIMIZED,
\(:FULLSCREEN . OUTPUT), OUTPUT the WM's OUTPUT it was told of, or :FULLSCREEN-LOST.")

(defun restore-window-id (window id)
  "Give WINDOW ID, the orrery id a saved state holds for it: the id slot's one
writer, which INSTALL-RESTORE alone calls, on a window no one has seen adopted.
It asserts that, since a window someone saw adopted keeps the id it was shown
with."
  (unless (window-new-p window)
    (error "orrery: a window already adopted cannot be given a saved id."))
  (setf (slot-value window 'id) id))

(defvar *activation-wait* 0.5
  "How many seconds a new window that no window claim accepts stays hidden, at
most, waiting to be claimed by activation token. Only a claim that carries a
token makes a window wait. Read when a window starts waiting.")

(defconstant +activation-token-lifetime+ 30
  "How many seconds river accepts an activation token the WM added. orrery cannot
ask, so this mirrors the river fork: it must equal the lifetime TokenExpiry.create
sets in river/ActivationManager.zig (DEC-458).")

(defvar *client-maximize* nil
  "Whether client maximise requests are honoured; NIL, the shipped value, drops
them. Clients that restore a saved maximised state ask for it when they map,
and in a tiling layout each would open covering its cell. Read when a maximise
event arrives, and at adoption, which advertises maximize only while it is
true.

RV-055 F-14 is a known limit, documented and not fixed: turning it off at the
REPL leaves a maximise flag already set in place, until the client asks to
unmaximise with the variable on again. The user's maximise :off still hides it.
It is meant to be set in the init file.")

(defun window-label (window)
  "What to call WINDOW: its title; without one, its app id; without either, \"\"."
  (or (window-title window) (window-app-id window) ""))

(defun window-of-app-p (window app-ids)
  "True when WINDOW's app id is APP-IDS, a string, or one of them, a list,
ignoring case. A window without an app id is of no app."
  (let ((app-id (window-app-id window)))
    (and app-id
         (member app-id (alexandria:ensure-list app-ids) :test #'string-equal)
         t)))

(defun write-window-attributes (window payload)
  "Merge PAYLOAD's map into WINDOW's record, or refuse it whole."
  (let ((new (merge-attributes (window-attributes window)
                               (attribute-payload-map payload))))
    (if (within-record-bounds-p new)
        (prog1 new (setf (window-attributes window) new))
        (refuse "orrery: window's attributes exceed ~D keys or ~D UTF-8 bytes"
                +max-attribute-keys+ +max-attribute-bytes+))))

(defun window-attribute (window key)
  "The value under KEY, a string, in WINDOW's attributes, a string or a list of
strings; NIL when there is none."
  (cdr (assoc key (window-attributes window) :test #'string=)))

(defstruct (output (:constructor make-output (proxy)))
  proxy
  (x 0 :type integer)
  (y 0 :type integer)
  (width 0 :type integer)
  (height 0 :type integer)
  (layer-output nil)                 ; river_layer_shell_output_v1, or NIL
  (non-exclusive-area nil)           ; a rect: the output less panels' zones
  (wl-output nil)                    ; its DESCRIBED-WL-OUTPUT, or NIL
  (identity nil))                    ; its DISPLAY-IDENTITY, once described

(defstruct (monitor (:constructor make-monitor (id)) (:copier nil))
  "A display, connected or not. The WM's first has no identity until an output takes it."
  (id nil :read-only t)  ; minted by the WM's minter
  (description nil)      ; as river gives it, or nil
  (connector nil)        ; the socket it is on, or was last, or nil
  (output nil)           ; its live OUTPUT while connected, or nil
  (held-context nil)     ; the context it keeps showing, or nil: it follows the shared one
  (host nil)             ; the monitor that has its windows while it is not connected, or nil
  ;; Its pad position (design § Pads), written only by pads.lisp and restore.
  ;; The current pad: a context of role :PAD out of WM-OVERLAYS, or nil.
  (current-pad nil)
  ;; True while the current pad is drawn here (SHOWN-PAD). True only with one.
  (pad-shown-p nil)
  ;; The last summon here: (SEAT WINDOW CELL), the seat that asked and both values of
  ;; KEYBOARD-FOCUS read after the summon settled, WINDOW nil while its keyboard is on
  ;; none; nil before any summon and after a hide.
  (pad-summoner nil))

(define-owned-slots monitor
  :owned (description connector output held-context host current-pad pad-shown-p
          pad-summoner))

(defmethod print-object ((monitor monitor) stream)
  ;; Short: a monitor and the context it holds each lead to the other.
  (print-unreadable-object (monitor stream :type t)
    (format stream "~A~@[ on ~A~]" (monitor-id monitor) (monitor-connector monitor))))

(defclass described-wl-output (wl-output)
  ((connector :initform nil :accessor pending-connector)
   (description :initform nil :accessor pending-description))
  (:documentation "The wl_output of an output, bound to learn which display it is:
the name and description river has sent, which count at done."))

(defun clock-instant ()
  "The current time as an instant: milliseconds since the Unix epoch, from
SB-EXT:GET-TIME-OF-DAY."
  (multiple-value-bind (seconds microseconds) (sb-ext:get-time-of-day)
    (+ (* seconds 1000) (floor microseconds 1000))))

(defun motion-instant ()
  "The current time on the clock slides and ticks run by: milliseconds, exact,
from the monotonic clock, which setting the time does not move. Only the
difference of two has a meaning."
  (multiple-value-bind (seconds nanoseconds)
      (sb-unix:clock-gettime sb-unix:clock-monotonic)
    (+ (* seconds 1000) (/ nanoseconds 1000000))))

(defclass wm ()
  ((display :initarg :display :reader wm-display)
   (display-name :initarg :display-name :reader wm-display-name)
   (manager :initarg :manager :accessor wm-manager)
   (thread :initform nil :accessor wm-thread
           :documentation "The WM thread, once the session has started it.")
   (mailbox :initform (make-mailbox) :reader wm-mailbox)
   (gate :initform (make-gate) :reader wm-gate
         :documentation "Other threads send requests through it; it closes
before the WM thread destroys the proxies and the display.")
   (wakes :initform (make-wakes) :reader wm-wakes
          :documentation "The manage sequences orrery is to ask for itself: at the
instants WAKE-AT sets, and at every tick while a strip slides or a fold moves
\(SIGNAL-MOTION). Closed, it means that no wake service runs, so none will come.")
   (message :initform nil :accessor wm-message
            :documentation "Orrery's own message, (TEXT . END), END the internal
real time at which it ends, or NIL before the first. Only SHOW-MESSAGE writes it.")
   (timed-calls :initform '() :accessor wm-timed-calls
                :documentation "The functions CALL-AT has yet to have called, each
(DEADLINE . FUNCTION), earliest first.")
   (lock-attempt :initform nil :accessor wm-lock-attempt
                 :documentation "The pending LOCK-ATTEMPT, or NIL when none is. Written
on the WM thread only.")
   (project-host :initarg :project-host :initform nil :reader wm-project-host
                 :documentation "The session's record of the loads of the project
registry: CONNECT makes it, and it retires as the WM is torn down.")
   (finished-p :initform nil :accessor wm-finished-p)
   (stopping :initform nil :accessor wm-stopping
             :documentation "How far the stop has gone: NIL while running;
:REQUESTED once END-SESSION has run; :LEAVING once every mode is left and the
eat cancels are sent, so the next manage sequence stops; :STOPPED once stop is
sent. Only END-SESSION, LEAVE-FOR-STOP and MANAGE write it.")
   (stop-re-requested :initform nil :accessor wm-stop-re-requested
                      :documentation "True once MANAGE has asked river again
for a sequence to carry a stop that an unwind left :REQUESTED. One per stop,
never cleared. Only MANAGE writes it.")
   (exit-requested :initform nil :accessor wm-exit-requested
                   :documentation "True while a request to end the whole
session waits for the end of a manage sequence. Only REQUEST-EXIT and
SEND-EXIT-SESSION write it.")
   (settling-retry :initform nil :accessor wm-settling-retry
                   :documentation "Where the one retry of a failed SETTLE-MONITORS
stands: NIL with none; :DUE from the failure until MANAGE, past the drain, asks;
:ASKED while the next sequence is the one asked for it. Written only by
SETTLE-MONITORS and ASK-FOR-SETTLING-RETRY.")
   (outputs :initform '() :accessor wm-outputs)
   (windows :initform '() :accessor wm-windows
            :documentation "Every window river has announced and not yet
reported closed, in arrival order. Which contexts hold each one is the trees'
business. Only ANNOUNCE-WINDOW adds to it and only REAP-CLOSED-WINDOWS removes
from it.")
   (minter :initarg :minter :initform (make-minter) :reader wm-minter
           :documentation "Returns a new id on each call: every window and
container id in the session comes from it.")
   (monitors :initform '() :accessor wm-monitors
             :documentation "The monitors, connected or not, last used first: at
least one from the start, and every display met since. Replaced whole, never
modified. Written only by ADD-MONITOR, USE-MONITOR and a restore.")
   (contexts :initform '() :accessor wm-contexts
             :documentation "The contexts of the sequence, most recently used
first: the first is the shared one, which every monitor that holds none shows.
PRESENTED-CELL answers the cell a monitor shows of its context, and SHOWING-CELL
the one that shows a given window. Written only by context.lisp, REMOVE-CONTEXT
and restore; built from the :CELL initarg when the WM is made.")
   (overlays :initform '() :accessor wm-overlays
             :documentation "The contexts outside the sequence, the pinned
context and the pads among them: which contexts hold a given window includes
these, and where the user can step excludes them. Written only by context.lisp
and restore.")
   (window-claims :initform '() :accessor wm-window-claims
                  :documentation "The pending window claims, oldest first
\(design § The claim). Written only by claims.lisp.")
   (holds :initform '() :accessor wm-holds
          :documentation "The new windows waiting to be claimed or for a size, an
alist from window to the internal real time its wait ends, or :SIZE. An entry may outlive the wait, so
PENDING-HOLD-P is the test of whether a window still waits. Entries are replaced,
never changed in place. Written only by claims.lisp.")
   (activations :initform '() :accessor wm-activations
                :documentation "The activations river has sent since the last
release step, oldest first, each (WINDOW . TOKEN). Written only by claims.lisp.")
   (copied-windows :initform '() :accessor wm-copied-windows
                   :documentation "The window clipboard: the windows COPY-WINDOWS
took, or CUT-WINDOWS, in order, until PASTE-WINDOWS empties it. Some may have closed
since. Only those commands write it, and a restart does not keep it.")
   (copied-context-id :initform nil :accessor wm-copied-context-id
                      :documentation "The id of the context whose root, or an embed of
which, was selected at the last COPY-WINDOWS, for PASTE-EMBED; else NIL.")
   (copied-monitor-id :initform nil :accessor wm-copied-monitor-id
                      :documentation "The id of the monitor of the cell whose root was
selected then, beside COPIED-CONTEXT-ID; NIL with it.")
   (seats :initform '() :accessor wm-seats
          :documentation "Seat records in arrival order: the first live one
is the primary seat.")
   (global-binder :initarg :global-binder :initform nil :reader wm-global-binder
                  :documentation "A function of a global's name and a proxy class
answering a new proxy of that class bound to it, or NIL: the session's registry
seam.")
   (xkb-bindings :initarg :xkb-bindings :reader wm-xkb-bindings
                 :documentation "The river_xkb_bindings_v1 global proxy.")
   (axis-bindings :initarg :axis-bindings :initform nil :reader wm-axis-bindings
                  :documentation "The river_axis_bindings_v1 global proxy, or NIL
when river does not offer it. Bound, wheels can be bound (IMP-064).")
   (wheels-named :initform '() :accessor wm-wheels-named
                 :documentation "The wheels this connection has been told river
cannot bind, so that each is named once. Written only by NAME-UNBOUND-WHEELS.")
   (activation-manager :initarg :activation-manager :initform nil
                       :reader wm-activation-manager
                       :documentation "The river_activation_manager_v1 global
proxy, or NIL when river does not offer it. Bound, a token can be minted, so a
new window can wait for its claim.")
   (layer-shell :initarg :layer-shell :initform nil :reader wm-layer-shell
                :documentation "The river_layer_shell_v1 global proxy, or NIL
when river does not offer it. Bound, it lets layer surfaces show (IMP-039).")
   (workspace-manager :initarg :workspace-manager :initform nil
                      :reader wm-workspace-manager
                      :documentation "The river_workspace_manager_v1 global proxy,
or NIL when river does not offer it. Bound, contexts show as workspaces in bars
(IMP-062).")
   (idle-notifier :initarg :idle-notifier :initform nil :reader wm-idle-notifier
                  :documentation "The ext_idle_notifier_v1 global proxy, or NIL
when river does not offer it. Bound, river says when a seat has had no input for
a while (IMP-251).")
   (viewporter :initarg :viewporter :initform nil :accessor wm-viewporter
               :documentation "The wp_viewporter global proxy, or NIL when river
does not offer it. Bound with WM-SINGLE-PIXEL-BUFFERS, the pad dim is one pixel
scaled.")
   (single-pixel-buffers :initarg :single-pixel-buffers :initform nil
                         :accessor wm-single-pixel-buffers
                         :documentation "The wp_single_pixel_buffer_manager_v1
global proxy, or NIL when river does not offer it. Bound with WM-VIEWPORTER, the
pad dim is one pixel scaled.")
   (workspace-group :initform nil :accessor wm-workspace-group
                    :documentation "The published workspace group, or NIL before
the first one is made. Written only by RECONCILE-WORKSPACES (workspaces.lisp).")
   (default-layer-output :initform nil :accessor wm-default-layer-output
                         :documentation "The layer-shell output set_default
was last sent for, or NIL. Written only by RECONCILE-LAYER-OUTPUTS.")
   (compositor :initarg :compositor :initform nil :accessor wm-compositor
               :documentation "The wl_compositor global proxy: chrome surfaces.")
   (shm :initarg :shm :initform nil :accessor wm-shm
        :documentation "The wl_shm global proxy: chrome buffers.")
   (chrome :initform (make-hash-table :test 'equal) :reader wm-chrome
           :documentation "The live chrome table: chrome item key to the
chrome-surface showing it. Written only by the chrome applier (chrome.lisp).")
   (unmapped :initform '() :accessor wm-unmapped
             :documentation "Chrome-surfaces taken off screen by a synced null
attach, destroyed at the start of the next render sequence's chrome step.")
   (rendered-layers :initform nil :accessor wm-rendered-layers
                    :documentation "The layers RENDER last drew, bottom to top,
as LAYER-RECORDS gives them: each with its cell, layer, monitor and the windows
it owned then. NIL before the first render. Only RENDER
writes it: pointer input reaches only a layout the user sees (design § The
pointer target).")
   (drawn-strips :initform '() :accessor wm-drawn-strips
                 :documentation "The strips RENDER last drew, an alist from cell to
DRAWN-STRIP: none for a strip that could not slide, so that the next render draws
it at rest. Replaced whole by each render, in ADVANCE-STRIPS alone.")
   (drawn-folds :initform '() :accessor wm-drawn-folds
                :documentation "The folds RENDER last drew, an alist from shown cell
to FOLDED-CELL. Replaced whole by each render, in ADVANCE-FOLDS alone (SL-047).")
   (tile-drag-since-render-p :initform nil :accessor wm-tile-drag-since-render-p
                             :documentation "True when a tile drag (TILE-DRAG-P)
runs, or has run since the last render and is over: GRAB-SITE sets it, and
ADVANCE-STRIPS, once it has read it, makes it whether one still runs.")
   (locked-p :initform nil :accessor wm-locked-p
             :documentation "The session lock: set by river's session_locked,
cleared by session_unlocked. No drag outlives a lock (DEC-130).")
   (river-locked-p :initform nil :accessor wm-river-locked-p
                   :documentation "What river last said of the session lock,
written as the event arrives. LOCKED-P follows through the mailbox, so it is late
when an earlier message unwinds. SETTLE-KEYBOARDS reads it, and LIVE-KEYMAP, which
says which binds a lock leaves live.")
   (started :initform (clock-instant) :reader wm-started
            :documentation "When orrery started, a CLOCK-INSTANT: read as the WM
is made, and never written again.")
   (river-session :initarg :river-session :initform nil :reader wm-river-session
                  :documentation "The token of the river session orrery started
in, a string, or NIL when it is unknown. Never written again: what is at the
socket's path later may be another river's.")
   (restored-p :initform nil :accessor wm-restored-p
               :documentation "True once a saved state has been installed, and
NIL until then, and after a restore that fails. Only SETTLE-RESTORE writes
it.")
   (config-loaded :initform nil :accessor wm-config-loaded
                  :documentation "When the init file last loaded completely, a
CLOCK-INSTANT, or NIL until a load completes.
Only the item RECORD-INIT-FILE-LOAD posts writes it.")
   (pending-restore :initarg :pending-restore :initform nil
                    :accessor wm-pending-restore
                    :documentation "The restore still owed to the WM: a saved
state, :APPLYING while SETTLE-RESTORE installs it, or NIL when none is
pending. START gives its first value; after that only SETTLE-RESTORE writes
it.")
   (held-p :initarg :held-p :initform nil :accessor wm-held-p
           :documentation "True while the hold is on: no window is adopted
into a cell and nothing is published, until RELEASE-RESTORE clears it (design
§ The hold).")
   (on-restore-failed :initarg :on-restore-failed :initform nil
                      :reader wm-on-restore-failed
                      :documentation "A function of no arguments, or NIL: called
when a pending restore fails to build, before SETTLE-RESTORE clears the slot,
so the saver learns of the failure before any publish (DEC-202).")
   (on-ready :initarg :on-ready :initform nil :reader wm-on-ready
             :documentation "A function of the WM, or NIL: called on the WM
thread once river has processed this instance's binds (REQUEST-READY). With NIL
no callback is made.")
   (quiet-adoption-p :initform nil :accessor wm-quiet-adoption-p
                     :documentation "True while a restore asks that this
sequence's adoption be quiet: the windows that opened while no orrery ran are
placed without taking the restored focus (design § Applying a restore, step
10). Only INSTALL-RESTORE sets it, and only ADOPT-NEW-WINDOWS reads and clears
it.")
   (actors :initform '() :accessor wm-actors
           :documentation "The actors noted since the last publish point, newest
first, each one of *ACTORS* (IMP-247). NOTE-ACTOR adds one and PUBLISH-STATE
empties it. Owned, so a unit that fails takes back the note it made.")
   (published-state :initform nil :accessor wm-published-state
                    :documentation "The snapshot last handed to the state
subscribers, or NIL before the first publish. Only PUBLISH-STATE writes it.")
   (state-subscribers :initarg :subscribers :initform '()
                      :accessor wm-state-subscribers
                      :documentation "The state subscribers, in the order they
are called: those the WM was made with, then those ADD-STATE-SUBSCRIBER
appended, less those it removed. Each is called with the old and the new
snapshot.")
   (derived-classifications :initform (classify-windows '() :classifiers '())
                            :accessor wm-derived-classifications
                            :documentation "The DERIVATION the latest derive step
made. Only DERIVE-CLASSIFICATIONS writes it.")))

(define-owned-slots wm
  :owned (monitors contexts overlays window-claims
          holds copied-windows copied-context-id copied-monitor-id tile-drag-since-render-p
          actors)
  :excluded ((display :e1) (display-name :e1) (manager :e1) (global-binder :e1)
             (xkb-bindings :e1) (axis-bindings :e1) (activation-manager :e1)
             (layer-shell :e1)
             (workspace-manager :e1) (idle-notifier :e1) (viewporter :e1) (single-pixel-buffers :e1)
             (compositor :e1) (shm :e1) (message :e7) (timed-calls :e7) (lock-attempt :e7)
             (finished-p :e2) (outputs :e2) (locked-p :e2) (river-locked-p :e2)
             (workspace-group :e3) (default-layer-output :e3) (chrome :e3)
             (unmapped :e3) (rendered-layers :e3) (drawn-strips :e3)
             (drawn-folds :e3) (derived-classifications :e3) (wheels-named :e3)
             (minter :e5)
             (activations :e6)
             (thread :e7) (mailbox :e7) (gate :e7) (wakes :e7) (project-host :e7)
             (stopping :e7) (stop-re-requested :e7) (exit-requested :e7)
             (settling-retry :e7)
             (published-state :e7) (state-subscribers :e7)
             (windows :lifecycle) (seats :lifecycle) (started :lifecycle)
             (river-session :lifecycle)
             (restored-p :lifecycle) (config-loaded :lifecycle)
             (pending-restore :lifecycle) (held-p :lifecycle)
             (on-restore-failed :lifecycle) (on-ready :lifecycle)
             (quiet-adoption-p :lifecycle)))

(defmethod initialize-instance :after ((wm wm) &key cell)
  "Give WM its first monitor, with no identity, then its contexts: the first wraps CELL
when one was passed, and a blank one follows when that is not blank; then its pinned
context, outside the sequence. A slot initform cannot read another slot, and a cell
passed as :CELL must be built with the WM's minter."
  (add-monitor wm)
  (initialize-contexts wm cell))

(defvar *wm* nil
  "The running WM, or NIL.")

(defun note-actor (wm actor)
  "Note that ACTOR, one of *ACTORS*, acted on WM in this manage sequence; NIL is
no note. The next publication carries the winner of those noted (WINNING-ACTOR)."
  (when actor
    (pushnew actor (wm-actors wm))))

(defun check-wm-thread (wm)
  "Signal an error when called on a thread other than WM's, once WM has one:
its state belongs to that thread, which other threads reach through
call-in-wm."
  (let ((thread (wm-thread wm)))
    (unless (or (null thread) (eq thread sb-thread:*current-thread*))
      (error "orrery: WM state read off the WM thread; use call-in-wm."))))

(defun output-rect (output)
  "The whole rect of OUTPUT, the area a fullscreen window covers: panels' zones
included."
  (rect (output-x output) (output-y output)
        (output-width output) (output-height output)))

;;; The layer-shell output: one river_layer_shell_output_v1 per output while
;;; the layer-shell global is bound. It reports the area panels leave free
;;; (REQ-019) and takes set_default, so a layer surface that names no output
;;; shows on the focused monitor's.

(defun reconcile-layer-outputs (wm)
  "Give each output of WM a layer-shell output if it has none, then make the
focused monitor's the default when it is not already, when WM has the
layer-shell global. Each is stored before its request is sent, so a failed
send is not repeated."
  (let ((layer-shell (wm-layer-shell wm)))
    (when layer-shell
      (dolist (output (wm-outputs wm))
        (ensure-protocol-object (output-layer-output output)
            (layer-output (make-instance 'river-layer-shell-output-v1))
          (river-layer-shell-v1-get-output layer-shell layer-output (output-proxy output))))
      (let* ((output (monitor-output (focused-monitor wm)))
             (layer-output (and output (output-layer-output output))))
        (unless (or (null layer-output)
                    (eq layer-output (wm-default-layer-output wm)))
          (setf (wm-default-layer-output wm) layer-output)
          (river-layer-shell-output-v1-set-default layer-output))))))

;;; Manage sequence: window management state.

;; PUBLISH-STATE is defined in restore.lisp, after this file; declaring it here
;; keeps the calls below free of undefined-function warnings.
(declaim (ftype (function (t) t) publish-state))
(declaim (ftype (function (t) t) settle-restore))
;; SETTLE-MONITORS is in displacement.lisp, after this file too.
(declaim (ftype (function (t) t) settle-monitors))

;; The window claims and holds (claims.lisp) are defined after this file too.
;; CLIENT-MINIMISES reads PENDING-HOLD-P; ADOPT-NEW-WINDOWS calls the rest.
(declaim (ftype (function (t t) t) sweep-window-claims))
(declaim (ftype (function (t t) t) release-held-windows))
(declaim (ftype (function (t t t) t) place-new-window))
(declaim (ftype (function (t t) t) arrival-cell))
(declaim (ftype (function (t t t) t) hold-window))
(declaim (ftype (function (t t) t) pending-hold-p))
(declaim (ftype (function (t) t) settle-adopted-claims))
;; Drag-session frame steps, drag.lisp: they run after the drain and after
;; ARRANGE (also after this file).
(declaim (ftype (function (t) t) write-carried-boxes))
(declaim (ftype (function (t) t) propose-drops))

;;; A stop takes two manage sequences (design § Stopping). An eat request lives
;;; on river's seat, and river makes every seat inert at stop, dropping requests
;;; buffered in the same sequence. So the first sequence leaves every mode and
;;; cancels eating, which river applies at its manage_finish; the second sends
;;; stop and nothing after it, since river leaves objects created after the stop
;;; uncreated and using them is a protocol error (ISS-005).

(defun end-session (wm)
  "Ask to end window management: mark WM :REQUESTED. MANAGE does the rest
over two sequences. A second call, say from two concurrent STOPs, changes
nothing. In a unit the mark is made at its commit (AT-COMMIT)."
  (at-commit "end-session request"
             (lambda ()
               (unless (wm-stopping wm)
                 (setf (wm-stopping wm) :requested)))))

(defun wm-running-p (wm)
  "True while river has not finished with WM and no stop is pending."
  (and (not (wm-finished-p wm))
       (not (wm-stopping wm))))

(defun send-manage-dirty (wm)
  "Ask river for one more manage sequence."
  (river-window-manager-v1-manage-dirty (wm-manager wm)))

(defun send (wm request)
  "Call REQUEST, which sends to river, and flush. Return NIL, sending nothing,
if the WM has stopped dispatching."
  (through-gate (wm-gate wm)
                (lambda ()
                  (funcall request)
                  (wl-display-flush (wm-display wm)))))

(defun send-manage-request (wm)
  "Ask river for one more manage sequence of WM, from any thread. Return NIL, as
SEND does, when WM has stopped dispatching."
  (send wm (lambda () (send-manage-dirty wm))))

(defun wake-at (wm deadline)
  "Ask for a manage sequence of WM at DEADLINE, an internal real time, or at once
when it has passed, from any thread. Answers true, or NIL when no wake service runs,
so that no wake will come. It is never cancelled: a sequence with nothing to do is
harmless."
  (set-wake (wm-wakes wm) deadline))

(defun call-at (wm deadline function)
  "Have FUNCTION called on the WM thread in the first manage sequence of WM at or
after DEADLINE, an internal real time: at the next one when no wake service runs.
It is never cancelled: what is called decides for itself. On the WM thread."
  (check-wm-thread wm)
  (if (wake-at wm deadline)
      (setf (wm-timed-calls wm)
            (merge 'list (wm-timed-calls wm) (list (cons deadline function)) #'< :key #'car))
      (progn (post (wm-mailbox wm) function)
             (send-manage-request wm))))

(defun post-timed-calls (wm)
  "Post each timed call of WM that is due, or every one when the wakes are closed,
earliest first."
  (let ((all-p (wakes-closed-p (wm-wakes wm)))
        (now (get-internal-real-time)))
    (loop for (deadline . function) = (first (wm-timed-calls wm))
          while (and function (or all-p (<= deadline now)))
          do (pop (wm-timed-calls wm))
             (post (wm-mailbox wm) function))))

(defvar *message-seconds* 4
  "How many seconds orrery's own message stays on screen. Read when it is shown.")

(defun show-message (wm text)
  "Show TEXT, as one line, on screen from the next render of WM for *MESSAGE-SECONDS*,
in place of any message there. On the WM thread. Where no wake service runs, it goes
at the first render after its time."
  (check-wm-thread wm)
  (let ((end (deadline-after *message-seconds*)))
    (setf (wm-message wm) (cons (on-one-line text) end))
    (wake-at wm end)))

(defun leave-for-stop (wm)
  "Return every live seat to root and send the eat cancel each needs. A
failure in either is reported to the sink, never passed on: the stop goes ahead
whatever fails. Then request the sequence that stops, and only after the
send, mark WM :LEAVING. A failed send leaves WM :REQUESTED, and MANAGE's
re-request of the stop asks again."
  (call-contained "leaving every mode for the stop" (lambda () (leave-every-mode wm)))
  (call-contained "cancelling eating for the stop" (lambda () (cancel-eating wm)))
  (send-manage-dirty wm)
  (setf (wm-stopping wm) :leaving))

(defun derive-classifications (wm)
  "Classify every attachable window of WM and replace its derivation with the
result, only once it is whole."
  (setf (wm-derived-classifications wm)
        (classify-windows (attachable-windows wm))))

(defun ask-for-settling-retry (wm)
  "Ask river for one more manage sequence of WM when its displays failed to settle in
this one, unless this is the sequence asked for that, or WM is stopping. So a lasting
fault costs one more sequence each time something else starts one, and never loops."
  (setf (wm-settling-retry wm)
        (and (eq (wm-settling-retry wm) :due)
             (not (wm-stopping wm))
             (call-contained "asking to settle the displays again"
                             (lambda () (send-manage-dirty wm) :asked)))))

(defun manage (wm)
  "One manage sequence, shaped by the stop phase it starts in (design § Stop
sequences that cannot strand the stop). :LEAVING sends stop, marks :STOPPED
and does nothing else, so no failing step can hold it up; :STOPPED does
nothing. Otherwise the ended drag slots are cleared, the restore owed applied,
the timed calls due posted (CALL-AT) and the mailbox drained one message at a
time. LEAVE-FOR-STOP comes first when the sequence started :REQUESTED, and after
the drain when a message marked WM :REQUESTED, so no failing step can hold up
the cancel. No window is adopted while the WM is held (see RELEASE-RESTORE). A
message that unwinds the drain asks for one more sequence for those it left
queued. However the sequence ends, a stop it left :REQUESTED is asked for once
more (RE-REQUEST-STOP-P), then it settles who has each seat's keyboard
(SETTLE-KEYBOARDS) and publishes the state it leaves to WM's state subscribers
(see PUBLISH-STATE), unless a rollback failed in it (*RESTORE-FAILED*): the
thread is ending, and nothing sees the state it left.
Of the ordinary steps, SETTLE-RESTORE and then SETTLE-MONITORS run before the
drain, so every message and every step after them sees the restored state and the
displays matched; the restore comes first, as it makes the monitors that are
matched to the outputs. ASK-FOR-SETTLING-RETRY runs once a message can settle them
no more, and before the steps that may fail. ACT-ON-PRESSES runs right
before ARRANGE, so a press on a bar focuses what it stands for in this
sequence and the arrangement that follows its own. REMEMBER-FALLBACKS runs once
closed windows and removed seats are gone and presses have acted, so each seat
left with no window to focus has one before ARRANGE. WRITE-CARRIED-BOXES runs
after the drain and before ARRANGE, so a carried float's box is written before
its plan is drawn. DERIVE-CLASSIFICATIONS runs after every step that changes a
fact a classifier reads and right before ARRANGE, so this sequence's plans carry
its classifications; a fault in it outside a classifier leaves the previous
derivation. SETTLE-DRAGS runs right after ARRANGE, so a drag whose
premises an earlier step broke ends in this sequence, and PROPOSE-DROPS runs
right after it, storing each running carry's proposal and hint. A request to
end the session goes after them all, so nothing orrery sends follows it (see
REQUEST-EXIT)."
  (let ((*restore-failed* nil))
    (unwind-protect
        (flet ((leave-if-requested ()
                 (when (eq (wm-stopping wm) :requested)
                   (leave-for-stop wm))))
          (case (wm-stopping wm)           ; as it was before this sequence
            (:leaving
             (river-window-manager-v1-stop (wm-manager wm))
             (setf (wm-stopping wm) :stopped))
            (:stopped)
            (t                              ; NIL or :REQUESTED
             (leave-if-requested)
             (clear-ended-drags wm)
             (settle-restore wm)
             (settle-monitors wm)
             (post-timed-calls wm)
             (drain (wm-mailbox wm)
                    :on-stranded (lambda ()
                                   (call-contained "the drain's request"
                                                   (lambda () (send-manage-dirty wm)))))
             (leave-if-requested)
             (ask-for-settling-retry wm)
             (reap-closed-windows wm)
             (unless (wm-held-p wm)
               (adopt-new-windows wm))
             (tidy-contexts wm)
             (reconcile-bindings wm)
             (reconcile-cursor-themes wm)
             (reconcile-layer-seats wm)
             (reconcile-idle-notifications wm)
             (reconcile-layer-outputs wm)
             (reconcile-workspaces wm)
             (act-on-presses wm)
             (reconcile-xkb-seats wm)
             (reap-removed-seats wm)
             (remember-fallbacks wm)
             (write-carried-boxes wm)
             (derive-classifications wm)
             (arrange wm)
             (settle-drags wm)
             (propose-drops wm)
             (send-focus wm)
             (when (wm-exit-requested wm)
               (send-exit-session wm)))))
      (when (re-request-stop-p (wm-stopping wm) (wm-stop-re-requested wm))
        (setf (wm-stop-re-requested wm) t)
        (call-contained "the stop's re-request" (lambda () (send-manage-dirty wm))))
      (unless *restore-failed*
        (settle-keyboards wm)
        (publish-state wm)))))

;;; Ending the session itself: river's own exit, which ends every client with it.

(defparameter *exit-session-since* 4
  "The version of river_window_manager_v1 that offers exit_session.")

(defparameter *xcursor-theme-since* 2
  "The version of river_seat_v1 that offers set_xcursor_theme.")

(defun exit-session-supported-p (wm)
  "True when WM's window manager global is bound at the version that offers
exit_session (*EXIT-SESSION-SINCE*)."
  (version-at-least-p (wm-manager wm) *exit-session-since*))

(defun exit-session-unsupported-text (wm)
  "Why exit_session cannot be sent to WM's manager."
  (format nil "orrery: river_window_manager_v1 is version ~D here, and ~
               exit_session is since ~D: the session stays up."
          (version (wm-manager wm)) *exit-session-since*))

(defun request-exit (wm)
  "Ask to end the Wayland session: river exits, and every client with it. MANAGE
sends the request at the end of the next sequence, so nothing orrery sends
follows it, as a stop does (ISS-005). A second call changes nothing. In a unit
the request is made at its commit (AT-COMMIT)."
  (at-commit "exit request" (lambda () (setf (wm-exit-requested wm) t))))

(defun send-exit-session (wm)
  "Send river's exit_session, and clear the request, sent or not. A manager
bound below the version that offers the request would marshal an opcode river
does not know, so warn and send nothing instead."
  (setf (wm-exit-requested wm) nil)
  (if (exit-session-supported-p wm)
      (river-window-manager-v1-exit-session (wm-manager wm))
      (warn "~A" (exit-session-unsupported-text wm))))

;;; Announce, reap and adopt: a window river announced enters the WM, then
;;; the tree and the seats; one it closed leaves them.

(defun announce-window (wm proxy node)
  "Make the window river announced as PROXY, with NODE and an id from WM's
minter, and add it last to WM's windows; return it."
  (let ((window (make-window proxy node (funcall (wm-minter wm)))))
    (setf (wm-windows wm) (append (wm-windows wm) (list window)))
    window))

(defun attachable-windows (wm)
  "The ATTACHABLE-P windows of WM, the ones an @ID can name, in WM order."
  (remove-if-not (lambda (window) (attachable-p wm window))
                 (wm-windows wm)))

(defun window-classifications (wm window)
  "WINDOW's records in WM's derivation: (values the classifications, their
sources), each NIL for a window the latest derive step did not classify."
  (let ((derivation (wm-derived-classifications wm)))
    (values (cdr (assoc window (derivation-values derivation)))
            (cdr (assoc window (derivation-sources derivation))))))

(defun window-by-id (wm id)
  "The window of WM whose id is ID (compared with EQUAL, DEC-090) that is attachable
(adopted and open), or NIL."
  (find id (attachable-windows wm) :key #'window-id :test #'equal))

(defun windows-with-attribute (key value &key (test #'string=) (wm *wm*))
  "The windows of WM, in WM order, among those an @ID can name, for which
ATTRIBUTE-MATCHES-P accepts KEY, VALUE and TEST. Signals off the WM thread
\(CHECK-WM-THREAD). To act on one from Lisp, pass the window object, not a
designator, to the command."
  (check-wm-thread wm)
  (remove-if-not (lambda (window)
                   (attribute-matches-p (window-attributes window) key value
                                        :test test))
                 (attachable-windows wm)))

(defun windows-of-process (pid parent-of &key (wm *wm*))
  "The windows of WM, in WM order, among those an @ID can name, that process
PID is in: those whose WINDOW-PID is the nearest pid of PID's PROCESS-ANCESTRY
by PARENT-OF that any of them has. A terminal started from a terminal's shell
is therefore not its parent's window. Signals off the WM thread
\(CHECK-WM-THREAD)."
  (check-wm-thread wm)
  (let ((windows (attachable-windows wm)))
    (loop for ancestor in (process-ancestry pid parent-of)
          thereis (remove ancestor windows :key #'window-pid :test-not #'eql))))

(defun reap-closed-windows (wm)
  "Drop every window river reported closed: first from every context's cell
\(and the stale plan with it), then from every seat's history, then destroy its
proxies and drop it from the WM's list."
  (let ((closed (remove-if-not #'window-closed-p (wm-windows wm))))
    (when closed
      ;; River has taken the windows and their decorations off screen; their
      ;; chrome goes before the objects it decorates.
      (dolist (window closed)
        (destroy-window-chrome wm window))
      (dolist (cell (wm-cells wm))
        (cell-remove-windows cell closed))
      ;; The occurrences go before the proxies do, so no seat names a window
      ;; river no longer has; each falls back to the next window of its own.
      (forget-occurrences wm (lambda (occurrence)
                               (member (occurrence-window occurrence) closed)))
      (dolist (window closed)
        (river-node-v1-destroy (window-node window))
        (river-window-v1-destroy (window-proxy window)))
      (setf (wm-windows wm) (remove-if #'window-closed-p (wm-windows wm)))
      (dolist (window (wm-windows wm))
        (when (member (window-parent window) closed)
          (setf (window-parent window) nil))))))

(defun greet-window (window)
  "Send WINDOW the three requests a window gets when it enters the WM: an
adopted window at adoption, and a window a restore matched, which is already
where the saved state put it."
  ;; Tiled windows fill the size proposed, rather than snapping to
  ;; their own increments (a terminal's cell grid, say).
  (river-window-v1-set-tiled (window-proxy window) '(:top :bottom :left :right))
  ;; No client title bars (DEC-046); decoration_hint is not read.
  (river-window-v1-use-ssd (window-proxy window))
  ;; The zooms the client may ask for (DEC-156). The request for a
  ;; window menu is ignored, so that is not advertised. A change to
  ;; *CLIENT-MAXIMIZE* affects the windows adopted afterwards.
  (river-window-v1-set-capabilities
   (window-proxy window)
   (if *client-maximize*
       '(:fullscreen :minimize :maximize)
       '(:fullscreen :minimize))))

(defun dialog-p (window)
  "True when WINDOW is a dialog as far as river tells: it has a parent."
  (and (window-parent window) t))

(defvar *new-window-floats-p* 'dialog-p
  "A function of a new window, true when it opens as a float (OPEN-DIALOG) and not where
the new-window policy puts it. Asked as the window is placed, and again after its client
has chosen a size (SIZE-AWAITED-P), but not for one a window claim gives a box. One that
fails is reported and counts as false.")

(defun new-window-floats-p (window)
  "What *NEW-WINDOW-FLOATS-P* answers for WINDOW, false when it fails."
  (call-contained "*new-window-floats-p*"
                  (lambda () (funcall *new-window-floats-p* window))))

(defun size-awaited-p (window)
  "True when WINDOW has no size to open as a float with: none remembered, and its client
has not said one yet."
  (and (null (window-remembered-box window))
       (zerop (window-width window))))

(defun place-adopted (wm window &optional claimed)
  "Place WINDOW, in no context, as an adoption does: in the cell CLAIMED for it, or with
none where ARRIVAL-CELL says, a dialog in the current context's LANDING-CELL.
It has its ADOPTION-MARKS, and enters as a dialog when it is to float
\(NEW-WINDOW-FLOATS-P), which joins no float, else following the focus there. It takes the
focus only where ARRIVAL-FOCUSED-P allows, when the window has no marks and the adoption is
not quiet \(WM-QUIET-ADOPTION-P). Return true; but place nothing and
return NIL for one that is to float and must wait for its size (SIZE-AWAITED-P)."
  (let* ((marks (adoption-marks window))
         (seat (primary-seat wm))
         (focus (not (or (wm-quiet-adoption-p wm) marks))))
    (cond ((not (new-window-floats-p window))
           (place-in-cell wm seat (list window) (or claimed (arrival-cell wm seat))
                          :focus focus :marks marks :follow t)
           t)
          ((size-awaited-p window) nil)
          (t
           (open-dialog wm seat window (or claimed (landing-cell wm (current-context wm)))
                        :focus focus :marks marks)
           t))))

(defun adopt-new-windows (wm &key (now (get-internal-real-time)))
  "Adopt each window river announced and did not close since the last manage
sequence: unless a cell already holds it, admit it as the window claim that names
it says (ADMIT-CLAIMED-WINDOW), else place it in the current context, or the overlay
whose float it joins (PLACE-ADOPTED), in the floating container that holds the focus
there if one does, or as a float of its own by a lone float that has it; either way
minimised when its client has asked for that (ADOPTION-MARKS), and then not focused. But a
window no claim names, while some claim could still take it by activation token,
waits instead, in no context, and so does one that is to float until its client has
chosen a size (PLACE-NEW-WINDOW). Then greet it; only then make it
wait (HOLD-WINDOW), and unless it waits forget its request to be minimised; then
clear its new mark, last. A placement or greet that signals leaves the window
marked new, so the next sequence resumes the adoption and gives it one context.

The sweep of the dead claims runs first, on every call, then the waiting windows
are decided, by the activations river sent and their deadlines
\(RELEASE-HELD-WINDOWS). Each claim whose window is adopted is removed and its
callback called once, guarded, however the rest ends: a window adopted before a
later one failed is still settled (design § Adoption with claims, DEC-287).

NOW is the clock the sweep and the holds read, so a test states it. A quiet
adoption (WM-QUIET-ADOPTION-P) places windows without taking the focus (design §
Applying a restore, step 10). The flag is cleared once the loop returns, so a
failure before or during an adoption leaves the next adoption quiet."
  (sweep-window-claims wm now)
  (unwind-protect
       (progn
         (release-held-windows wm now)
         (dolist (window (wm-windows wm))
           (when (and (window-new-p window)
                      (not (window-closed-p window)))
             ;; A resumed adoption after a failed placement must not place it
             ;; twice, even when the current context moved in between.
             (let ((deadline (unless (window-contexts wm window)
                               (place-new-window wm window now))))
               (greet-window window)
               (unless (and deadline (hold-window wm window deadline))
                 (setf (window-minimize-requested-p window) nil))
               (setf (window-new-p window) nil))))
         (setf (wm-quiet-adoption-p wm) nil))
    (settle-adopted-claims wm)))

;;; Client state: what a client asked for, and what it was told.

(defun window-zoom-requested-p (window zoom)
  "Whether WINDOW's client asked to enter ZOOM: :FULLSCREEN or :MAXIMIZED."
  (ecase zoom
    (:fullscreen (window-fullscreen-requested-p window))
    (:maximized (window-maximize-requested-p window))))

(defun (setf window-zoom-requested-p) (on-p window zoom)
  "Record that WINDOW's client asked to enter (ON-P) or leave ZOOM."
  (ecase zoom
    (:fullscreen (setf (window-fullscreen-requested-p window) on-p))
    (:maximized (setf (window-maximize-requested-p window) on-p))))

(defun client-requests (wm window zoom on-p)
  "Record that WINDOW's client asked to enter (ON-P) or leave ZOOM, and clear
ZOOM's mark on every occurrence of WINDOW, tiled or floating."
  (setf (window-zoom-requested-p window zoom) on-p)
  ;; The newer act wins over the user's marks of that zoom, everywhere
  ;; (DEC-157); the other zoom's marks stay. A window in no cell yet, adopted
  ;; or not, only gets its flag set.
  (dolist (cell (window-cells wm window))
    (edit-marks cell window
                (lambda (marks)
                  (with-mark marks zoom nil)))))

(defun record-lost-fullscreen (wm output)
  "Record that river ended fullscreen for the windows on OUTPUT, as it does when
an output goes: each window told it is fullscreen on OUTPUT becomes
:FULLSCREEN-LOST, and nothing is sent. What each was told decides, whatever is
laid out now: every window is recorded, those in a hidden context included."
  (let ((told (cons :fullscreen output)))
    (dolist (window (wm-windows wm))
      (when (equal told (window-informed-zoom window))
        (setf (window-informed-zoom window) :fullscreen-lost)))))

(defun forget-output (wm output)
  "Take OUTPUT, which river has removed, out of WM's, first recording the fullscreen river
ended there (RECORD-LOST-FULLSCREEN, DEC-157), and forgetting that it was the default for
panels. A monitor keeps it as its own."
  (record-lost-fullscreen wm output)
  (when (eq (output-layer-output output) (wm-default-layer-output wm))
    (setf (wm-default-layer-output wm) nil))
  (setf (wm-outputs wm) (remove output (wm-outputs wm))))

;;; Arrange and render: evaluate the tree once per manage sequence, then send
;;; the operations the plan implies. The appliers make no decisions.

(defun previewed-forest (seat cell wm)
  "CELL's forest as SEAT's pending gesture previews it: when SEAT's candidate
\(PENDING-CANDIDATE) is in CELL, UNSUPPRESSING the gesture's subject
\(PENDING-SUBJECT), so a suppressed candidate is shown open (DEC-357); CELL's forest
as WM shows it (SHOWN-FOREST) otherwise."
  (let ((forest (shown-forest wm cell))
        (candidate (pending-candidate seat wm)))
    (if (and candidate (eq cell (occurrence-cell candidate)))
        (multiple-value-call #'cons
          (unsuppressing (car forest) (cdr forest) (pending-subject seat wm)))
        forest)))

(defun wm-dialogs (wm)
  "The windows of WM that are dialogs now (DIALOG-P), whatever *NEW-WINDOW-FLOATS-P* made
of them: a float its config chose for another reason is an ordinary window."
  (remove-if-not #'dialog-p (wm-windows wm)))

(defun dialogs-above (wm floating)
  "What STACKED-ABOVE keeps in FLOATING, a floating list: each window of WM that floats
there alone, before the windows of the float that holds its parent (IMP-260)."
  (loop for window in (wm-windows wm)
        for parent = (window-parent window)
        for below = (and parent
                         (floating-entry floating window)
                         (holding-entry floating parent))
        when below
          collect (cons window (item-windows (child-item below)))))

(defun plan-inputs (wm &optional (cell (presented-cell wm)) (preview t))
  "The PLAN-INPUTS of CELL, WM's current cell by default, with no zoom: the style is
its context's (CELL-STYLE) and the camera CELL's (see CELL-CAMERA). The primary
seat's gesture is previewed (PREVIEWED-FOREST, SEAT-HISTORY) unless PREVIEW is nil,
which reads CELL's SHOWN-FOREST and the stored history (SEAT-STORED-HISTORY). The
stacking is that history's windows CELL owns, suppressed ones too
\(SEAT-OWNED-HISTORY): a shaded float keeps its place among the floats, and a dialog is
above its parent whichever has the focus (DIALOGS-ABOVE). The dialogs are WM's
\(WM-DIALOGS). The focus
history is that less the windows the forest suppresses (SEAT-FOCUS-HISTORY). The
camera follows the far end of the seat's run while it is selecting
\(SELECTING-FAR-END). The classifications are the values of WM's latest
derivation; no classifier is called. The only place they are chosen."
  (let* ((seat (primary-seat wm))
         (forest (if preview (previewed-forest seat cell wm) (shown-forest wm cell)))
         (history (if preview (seat-history seat wm) (seat-stored-history seat))))
    (make-plan-inputs :tree (car forest)
                      :floating (cdr forest)
                      :area (cell-area wm cell)
                      :history (seat-focus-history seat cell wm history forest)
                      :style (cell-style wm cell)
                      :camera (cell-camera cell)
                      :stacking (stacked-above (seat-owned-history seat cell wm history)
                                               (dialogs-above wm (cdr forest)))
                      :dialogs (wm-dialogs wm)
                      :follow (selecting-far-end seat cell wm)
                      :classifications (derivation-values
                                        (wm-derived-classifications wm)))))

(defun write-float-box (wm cell item box function)
  "Set ITEM's float box in CELL to (FUNCTION BOX AREA STYLE): BOX is the box
the edit starts from, and AREA and STYLE are the rendered ones the edit is
displayed with, STYLE the FLOATING-STYLE, read by PLAN-INPUTS of CELL, so an edit a clamp held back leaves
no blind zone. ITEM is a whole float's item or a window inside one, found across
versions (ENTRY-OF, else HOLDING-ENTRY). Writes through EDIT-FLOATING, and only
when the box differs. The one writer both a moving and a resizing of a float's
box go through."
  (flet ((entry-of-item (floating)
           (or (entry-of floating item) (holding-entry floating item))))
    (let* ((inputs (plan-inputs wm cell))
           (entry (entry-of-item (cell-floating cell)))
           (new (and entry (funcall function box (plan-inputs-area inputs)
                                    (floating-style (plan-inputs-style inputs))))))
      (when (and entry (not (equalp new (child-box entry))))
        (edit-floating cell
                       (lambda (floating)
                         (let ((entry (entry-of-item floating)))
                           (if entry
                               (substitute (child-with entry :box new)
                                           entry floating :test #'eq)
                               floating)))))
      (or new box))))

;;; A resize reads one thing no other box edit does: the least extent WINDOW's
;;; client will take. Both of the calls that resize -- a grow drag and the
;;; stretch keys -- go through these, so the floor reaches the geometry one way.

(defun window-size (window)
  "The size WINDOW last reported: (values width height)."
  (values (window-width window) (window-height window)))

(defun window-min-size (window)
  "The least extent WINDOW's client will take, as (values width height), from the
hint river sends it: 0 on an axis the client has no preference on, and before it
has said anything. The size it reports is a different question -- where it is
drawn, not how small it may be (IMP-111, IMP-091)."
  (values (window-min-width window) (window-min-height window)))

(defun float-least (item)
  "The least extent ITEM, what a float holds, will take, as the rect a float's geometry
threads: a zero origin and the WINDOW-MIN-SIZE of a window. A container has none."
  (if (container-p item)
      +no-least+
      (multiple-value-call #'rect 0 0 (window-min-size item))))

(defun resized-float-box (item box area style edges dx dy)
  "The box the float of ITEM lands in when its EDGES moved by DX and DY: RESIZED-BOX,
holding the sides where the client itself draws its line (FLOAT-LEAST)."
  (resized-box box area style edges dx dy (float-least item)))

(defun stretched-float-box (item box area style edge share)
  "The box the float of ITEM lands in when EDGE moved out by SHARE of its extent:
STRETCHED-BOX, to the same floor RESIZED-FLOAT-BOX keeps."
  (stretched-box box area style edge share (float-least item)))

(defun wm-zoom-inputs (wm cell)
  "What the zoom of CELL's plan is resolved from in WM: a ZOOM-INPUTS of
WINDOW-ZOOM-REQUESTED-P, the whole rect of CELL's monitor (MONITOR-RECT) and the windows
CELL's tiers own (OWNED-WINDOWS), or NIL while that monitor has no output. A CELL above the
one in focus on its monitor shows no zoom, which would cover that window (ABOVE-FOCUS-P)."
  (let ((rect (monitor-rect (cell-display-monitor wm cell)))
        (owned (unless (above-focus-p cell (primary-seat wm) wm)
                 (owned-windows wm cell))))
    (when rect
      (make-zoom-inputs #'window-zoom-requested-p rect
                        (lambda (window) (member window owned :test #'eq))))))

(defun fresh-plan (&optional (wm *wm*) (cell (presented-cell wm)) (preview t))
  "The rule plan of CELL's tree and floating list as it is now, evaluated without
storing; CELL is the current cell unless one is given, as the toggle reads its
context's cell, and the primary seat's gesture previewed unless PREVIEW is nil
\(PLAN-INPUTS). On the WM thread only: without CELL, PRESENTED-CELL's guard runs
before PLAN-INPUTS reads any WM state; a caller passing CELL is already on it."
  (evaluate-cell (plan-inputs wm cell preview)))

(defun shown-plan-inputs (wm cell)
  "The PLAN-INPUTS of CELL with its zoom (WM-ZOOM-INPUTS): what a plan shown on the
display is evaluated from. The one gatherer of them, for ARRANGE, DISPLAY-PLAN and
DROP-HINT."
  (plan-inputs-with (plan-inputs wm cell) :zoom (wm-zoom-inputs wm cell)))

(defun display-plan (&optional (wm *wm*) (cell (presented-cell wm)))
  "The plan ARRANGE would show for CELL now, unstored: EVALUATE-CELL of its
SHOWN-PLAN-INPUTS. On the WM thread only."
  (evaluate-cell (shown-plan-inputs wm cell)))

;; The display at rest is defined in tiers.lisp, after this file.
(declaim (ftype (function (t) t) target-tiers))

(defun awaiting-display-p (wm window)
  "True when the display of WINDOW of WM may be one river has announced and orrery not yet
identified: an output is no monitor's, and each cell that holds WINDOW is that of a monitor
that is not connected."
  (let ((cells (and (unmatched-outputs wm) (window-cells wm window))))
    (and cells
         (notany (lambda (cell) (monitor-output (cell-monitor wm cell))) cells))))

(defun arrange (wm)
  "Replan each shown cell in its monitor's area, showing the zoom its active window's
marks and client requests resolve to for the windows its tiers own; then, for
each tier of the display at rest (TARGET-TIERS), propose each of its plan's
windows' size and tell its client of the zoom it is now in, on the output of the
tier's monitor, when that changed, recording it once sent. Last, propose 0 x 0 to each adopted window never sent a
size, as one minimised or hidden since it arrived: river neither starts nor closes a window before.
One on a display not yet identified waits for it (AWAITING-DISPLAY-P).
Every shown cell is replanned, an empty one too, so no stale plan is drawn: a cell
whose evaluation fails, its inputs included, is reported and given the empty plan,
and keeps its camera, the others still arranged."
  (dolist (cell (shown-cells wm))
    (call-contained "arranging a cell"
                    (lambda () (replan cell (shown-plan-inputs wm cell)))
                    :on-failure (lambda (condition)
                                  (declare (ignore condition))
                                  (clear-plan cell))))
  ;; the target tiers: a client's size is its place at rest, never a frame's
  (dolist (tier (target-tiers wm))
    (let ((plan (tier-plan tier))
          (output (monitor-output (tier-monitor tier))))
      (send-operations wm (arrange-operations plan))
      (send-operations wm (zoom-operations plan #'window-informed-zoom output))
      (loop for (window) in (plan-windows plan)
            do (setf (window-informed-zoom window)
                     (told-zoom plan window output)))))
  (dolist (window (wm-windows wm))
    (when (and (not (window-proposed-p window)) (attachable-p wm window)
               (not (awaiting-display-p wm window)))
      (propose-size window 0 0))))

;;; Appliers: the river requests a plan's operations stand for.

(defparameter *content-clip-since* 3
  "The version of river_window_manager_v1 from which its windows offer
set_content_clip_box: river makes each window object at the version its manager
is bound at.")

(defun content-clip-supported-p (wm)
  "True when WM's window manager global is bound at the version that offers
set_content_clip_box (*CONTENT-CLIP-SINCE*), and so are the windows river made
with it."
  (version-at-least-p (wm-manager wm) *content-clip-since*))

(defun propose-size (window width height)
  "Propose WIDTH x HEIGHT to WINDOW, and record that a size was sent. 0 x 0 lets
the client choose its own."
  (river-window-v1-propose-dimensions (window-proxy window) width height)
  (setf (window-proposed-p window) t))

(defun send-operations (wm operations)
  "Send the river request for each of OPERATIONS, a plan's operations."
  (dolist (operation operations)
    (send-operation wm operation)))

(defun send-operation (wm operation)
  "Send the river request for OPERATION, a plan operation. A :clip or :window-clip is
dropped for a river too old to offer set_content_clip_box: the client draws unclipped,
as it did before render clipped it. A :window-clip is recorded in the window: it has one
while the box has a size."
  (destructuring-bind (kind window &rest arguments) operation
    (ecase kind
      (:propose (apply #'propose-size window arguments))
      (:show (river-window-v1-show (window-proxy window)))
      (:hide (river-window-v1-hide (window-proxy window)))
      (:position (apply #'river-node-v1-set-position (window-node window) arguments))
      ;; See WINDOW-RENDER-OPERATIONS for what each of the two clips does.
      (:clip (when (content-clip-supported-p wm)
               (apply #'river-window-v1-set-content-clip-box
                      (window-proxy window) arguments)))
      (:window-clip
       (when (content-clip-supported-p wm)
         (destructuring-bind (x y width height) arguments
           (river-window-v1-set-clip-box (window-proxy window) x y width height)
           (setf (window-clipped-p window) (and (plusp width) (plusp height))))))
      (:top (river-node-v1-place-top (window-node window)))
      (:inform-maximized (river-window-v1-inform-maximized (window-proxy window)))
      (:inform-unmaximized (river-window-v1-inform-unmaximized (window-proxy window)))
      (:inform-fullscreen (river-window-v1-inform-fullscreen (window-proxy window)))
      (:inform-not-fullscreen (river-window-v1-inform-not-fullscreen (window-proxy window)))
      (:exit-fullscreen (river-window-v1-exit-fullscreen (window-proxy window)))
      (:fullscreen (river-window-v1-fullscreen (window-proxy window)
                                               (output-proxy (first arguments)))))))

(defun send-raise-operation (wm operation)
  "Send the request that raises what OPERATION, from raise-operations, names:
:top through SEND-OPERATION, :raise-chrome through RAISE-CHROME. It decides
nothing."
  (ecase (first operation)
    (:top (send-operation wm operation))
    (:raise-chrome (raise-chrome wm (second operation)))))

(defun send-raise-operations (wm operations)
  "Send each of OPERATIONS, from raise-operations, as its own CALL-CONTAINED
step: one raise that fails is reported and the next still goes, :top included."
  (dolist (operation operations)
    (call-contained "raise" (lambda () (send-raise-operation wm operation)))))

;;; Render sequence: rendering state.

;; What a cell shows and where it is stored are defined in embeds.lisp, and where a
;; pending split goes in membership.lisp, both after this file.
(declaim (ftype (function (t t) t) shown-forest item-caption pending-split)
         (ftype (function (t t &optional t) t) cell-holding-tree))

(defun outlined-items (wm seat plan cell focus)
  "The items PLAN, of CELL, outlines for SEAT, whose focus is FOCUS: the run its
selection stands for, unless that is one window and the seat is not selecting. The
selection is read in the stored tree it was made in (CELL-HOLDING-TREE), an embed's home's
as may be, while PLAN is of the trees CELL shows, and its items are found again in PLAN's."
  (let* ((drawn (plan-holding-tree plan focus))
         (shown (destructuring-bind (tree . floating) (shown-forest wm cell)
                  (holding-tree tree floating focus)))
         (items (selected-items (seat-selection seat)
                                (if (eq drawn shown)
                                    (cell-holding-tree cell focus wm)
                                    drawn)
                                focus (seat-stored-history seat))))
    (when (or (seat-selecting-p seat)
              (rest items)
              (container-p (first items)))
      (loop for item in items
            for found = (item-in-tree drawn item)
            when found collect found))))

(defun pad-dim-chrome (plan rect monitor)
  "The pad dim the shown pad's tier asks for, whose composed plan is PLAN, as a
list: one item over RECT, the whole rect of the monitor of id MONITOR, in PLAN's
style's :PAD-DIM colour while PLAN places a visible window, else NIL; NIL too
without RECT, a rect with no area, or a style."
  (let ((style (plan-style plan)))
    (when (and rect (has-area-p rect) style (plan-places-visible-window-p plan))
      (list (pad-dim-item rect (style-pad-dim style) monitor)))))

(defun message-chrome (wm)
  "WM's message as a list of its chrome item, over the focused monitor's area; NIL
when there is none to show."
  (let ((message (wm-message wm)))
    (when message
      (destructuring-bind (text . end) message
        (alexandria:ensure-list
         (message-item text end (get-internal-real-time)
                       (monitor-area (focused-monitor wm)) *style*
                       #'text-width))))))

(defun tier-chrome (wm tiers window cell)
  "The chrome each of TIERS asks for, one list per tier, parallel to TIERS and
read bottom to top, each tier's CHROME-PARTS of its own plan: one list per
picture, then its interaction outlines. The focus goes only to the tier whose
cell is the keyboard's and holds its window (TIER-FOCUS), so the keyboard's ring
is the focused one and no other tier's is (DEC-260); the selection outline only
by that tier too, read against the tree that holds its WINDOW, the tiles' or a
float's: a selection applies only under the focus it was made in (DEC-083); the
strip of a pending split (PENDING-SPLIT) only by the tier that holds its target and
is of the keyboard's cell; the
carry's drop outlines only by the drawn tier of the drag's cell that holds ITEM
(CARRY-LAYER); and strips whose press carries the tier's cell. Only the drawn
tiers of TIERS (DRAWN-TIERS) ask for anything: no tier above one whose plan shows
a fullscreen window does, since river draws that window over every other and its
chrome would stay on screen without it.
An undrawn tier's entry is NIL. A tier's container chrome is keyed by its monitor,
and each monitor's tier of the pad it shows also asks for the dim of that monitor, at
the front of its first part, while it is drawn and its plan places a visible window
where the output and style are known. WINDOW and CELL are the pair the primary seat's
SHOWN-FOCUS answers."
  (let* ((seat (primary-seat wm))
         (carry (running-carry wm))
         (split (pending-split wm seat))
         (split-cell (nth-value 1 (keyboard-focus seat wm)))
         (drawn (drawn-tiers tiers)))
    (loop for tail on tiers
          for tier = (first tail)
          collect (when (member tier drawn :test #'eq)
                    (let* ((plan (tier-plan tier))
                           (that-cell (tier-cell tier))
                           (focus (tier-focus tier window cell))
                           (monitor (tier-monitor tier))
                           (id (monitor-id monitor))
                           (parts (chrome-parts
                                   plan #'window-size
                                   (lambda (item) (item-caption wm item))
                                   focus
                                   (and focus
                                        (outlined-items wm seat plan that-cell
                                                        focus))
                                   :cell that-cell
                                   :monitor id
                                   :split (and split
                                               (tier-focus tier (hint-target split)
                                                           split-cell)
                                               split)
                                   :drag (and carry
                                              (eq (drag-cell carry) that-cell)
                                              (eq (tier-layer tier)
                                                  (destructuring-bind (tree . floating)
                                                      (shown-forest wm that-cell)
                                                    (carry-layer carry tree floating)))
                                              carry)))
                           (pad (shown-pad wm monitor))
                           (dim (and pad
                                     (eq that-cell (context-cell pad monitor))
                                     (pad-dim-chrome plan (monitor-rect monitor)
                                                     id))))
                      (cons (append dim (first parts)) (rest parts)))))))

(defun live-windows (wm)
  "WM's windows that river has as live: adopted and not yet closed. A window
river announced since the last manage sequence is not adopted and is left out."
  (remove-if (lambda (window) (or (window-new-p window)
                                  (window-closed-p window)))
             (wm-windows wm)))

;;; The strips that slide. Render alone starts, advances and ends their motions: the
;;; layout holds only where a strip rests. See SL-037 design § Render moves the
;;; strip.

;; The strip a cell was last drawn with is defined in tiers.lisp, after this file.
(declaim (ftype (function (t t) t) cell-drawn-strip))

;; Whether a tile drag runs is drag.lisp's to say, also after this file.
(declaim (ftype (function (t) t) tile-drag-running-p))

(defun easing-possible-p (wm tiers)
  "True when WM can slide a strip of TIERS, one monitor's stack: no tier shows a
fullscreen window, which hides the strip, and the wakes are open. Closed, nothing
asks for the frames that would finish a slide."
  (not (or (some #'plan-fullscreen-p (mapcar #'tier-plan tiers))
           (wakes-closed-p (wm-wakes wm)))))

(defun warn-of-motion-settings (plan)
  "Warn that the strip of PLAN moved at once, and name each setting at fault."
  (warn "orrery: a strip did not slide, for its invalid~{ ~(~S~) ~S~^,~}."
        (invalid-motion-params (rule-params (plan-tree plan)))))

(defun signal-motion (wm)
  "Have WM's wakes tick while a drawn strip is off its rest or a fold moves, and
not otherwise. It is written only on a change: every write wakes the thread that
waits. TICKING-P is read without the lock, since only this writes it."
  (let ((wakes (wm-wakes wm))
        (moving-p (or (notevery (lambda (entry)
                                  (zerop (drawn-strip-offset (cdr entry))))
                                (wm-drawn-strips wm))
                      (some (lambda (entry) (folded-cell-moving-p (cdr entry)))
                            (wm-drawn-folds wm)))))
    (unless (eq moving-p (wakes-ticking-p wakes))
      (set-ticking wakes moving-p))))

;;; The folds (SL-047). A cell whose accordion folds is drawn from a
;;; second evaluation, its frame plan, while the fold moves; at rest, from its
;;; target plan.

(defstruct (folded-cell (:copier nil))
  "A cell as a render drew its folds: the TARGET plan they were worked out
against, the FOLDS drawn, an alist of container id to DRAWN-FOLD, and the PLAN
they drew."
  (target nil :read-only t)
  (folds nil :read-only t)
  (plan nil :read-only t))

(defun folded-cell-moving-p (folded)
  "True when a fold of FOLDED, a folded cell, moves."
  (and (some (lambda (entry) (drawn-fold-motions (cdr entry)))
             (folded-cell-folds folded))
       t))

(defun redrawn-cell (wm cell target last-folds instant)
  "A folded cell for CELL, evaluated again against TARGET under LAST-FOLDS, the folds
last drawn in it, at INSTANT. A failing evaluation, its inputs included, is
reported and answers an entry at rest on TARGET with no folds, so CELL is drawn
on its stored plan: never the older entry, whose frame CELL no longer shows."
  (call-contained "evaluating a cell's folds"
                  (lambda ()
                    (multiple-value-bind (plan folds)
                        (call-with-folds
                         last-folds instant
                         (lambda () (evaluate-cell (shown-plan-inputs wm cell))))
                      (make-folded-cell :target target :folds folds :plan plan)))
                  :on-failure (lambda (condition)
                                (declare (ignore condition))
                                (make-folded-cell :target target :plan target))))

(defun advance-folds (wm instant)
  "Replace WM's drawn folds with those of the render under way, each shown cell's
following the folds last drawn in it, at INSTANT of the motion clock: the one
writer of WM-DRAWN-FOLDS. A cell whose target plan is the one last drawn against,
with no fold moving, keeps its entry; any other is evaluated again under its folds
\(REDRAWN-CELL). With the wakes closed nothing folds."
  (let ((possible-p (not (wakes-closed-p (wm-wakes wm))))
        (last-drawn (wm-drawn-folds wm)))
    (setf (wm-drawn-folds wm)
          (loop for cell in (shown-cells wm)
                for target = (cell-plan cell)
                for last = (cdr (assoc cell last-drawn :test #'eq))
                collect (cons cell
                              (if (and last (eq target (folded-cell-target last))
                                       (not (folded-cell-moving-p last)))
                                  last
                                  (redrawn-cell wm cell target
                                                (and last possible-p
                                                     (folded-cell-folds last))
                                                instant)))))))

(defun advance-strips (wm instant)
  "Replace WM's drawn strips with those of the render under way, each following the
one last drawn in its cell (STRIP-AFTER) at INSTANT of the motion clock: the
one writer of WM-DRAWN-STRIPS. Only a strip that can slide is recorded, so any
other is at rest, and so is the render after it. When a tile drag has run since the
last render (WM-TILE-DRAG-SINCE-RENDER-P) each strip is at rest too, but recorded, so
that the next scroll slides."
  (let ((tiers (target-tiers wm)))
    (flet ((advanced (tier)
             (let ((cell (tier-cell tier))
                   (plan (tier-plan tier)))
               (multiple-value-bind (strip invalid-p)
                   (strip-after (unless (wm-tile-drag-since-render-p wm)
                                  (cell-drawn-strip wm cell))
                                plan instant)
                 (when invalid-p (warn-of-motion-settings plan))
                 (cons cell strip)))))
      (setf (wm-drawn-strips wm)
            (loop for tier in tiers
                  when (and (eq :tiled (tier-layer tier))
                            (easing-strip-p (tier-plan tier))
                            (easing-possible-p
                             wm (monitor-tiers tiers (tier-monitor tier))))
                    collect (advanced tier))
            (wm-tile-drag-since-render-p wm) (tile-drag-running-p wm)))))

(defun advance-motion (wm)
  "Advance WM's folds and then its strips for the render under way, at one
reading of the motion clock, and signal whether anything still moves."
  (let ((instant (motion-instant)))
    (advance-folds wm instant)
    (advance-strips wm instant))
  (signal-motion wm))

(defun render (wm)
  "Put the display on screen: first each fold and strip that moves is advanced
\(ADVANCE-MOTION), then the window operations of WM's tiers, hiding each live window no
tier places; then each tier's chrome, first destroying what the last render unmapped;
then the raise list, which raises each tier's stack bottom to top, the interaction
outlines once above them all and the message (SHOW-MESSAGE), which is chrome of no tier,
above those. A tier's windows and chrome are cut at its monitor's edge (CUT-RECT); the
message is not. The tiers and the primary seat's shown focus (SHOWN-FOCUS) are read once
a pass. The chrome functions are in chrome.lisp. Records the layers drawn in
RENDERED-LAYERS."
  (advance-motion wm)
  (let* ((seat (primary-seat wm))
         (tiers (wm-tiers wm)))
    (multiple-value-bind (window cell) (shown-focus seat wm)
      (flet ((cut-of (tier) (cut-rect (tier-monitor tier) wm)))
        (send-operations wm (display-render-operations tiers (live-windows wm)
                                                       #'window-size #'cut-of
                                                       #'window-clipped-p))
        (setf (wm-rendered-layers wm) (layer-records tiers))
        (destroy-unmapped-chrome wm)
        (let* ((parts (tier-chrome wm tiers window cell))
               (message (message-chrome wm))
               (chrome (append (loop for tier in tiers
                                     for its-parts in parts
                                     append (cut-chrome (joined-chrome its-parts)
                                                        (cut-of tier)))
                               message)))
          (apply-chrome wm (chrome-operations (live-chrome-items wm) chrome))
          (send-raise-operations wm (raise-operations tiers parts window cell
                                                      message)))))))
