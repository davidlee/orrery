(in-package #:orrery.river)

;;; Adapters from river protocol events to WM state. Keep them thin: each
;;; records what river said, or runs one step from wm.lisp.

(defmethod dispatch-wayland-event :around ((target wayland-proxy) opcode arguments)
  "Offer a way past a failing handler, so a bug doesn't take the WM down."
  (declare (ignore opcode arguments))
  (restart-case (call-next-method)
    (skip-event ()
      :report "Skip this Wayland event and keep the WM running."
      nil)))

;;; Readiness: river has processed this instance's binds

(defclass ready-callback (wl-callback)
  ((wm :initarg :wm :reader ready-callback-wm))
  (:documentation "A wl_display.sync that calls WM's on-ready function once river
answers it. Made and dispatched on the WM thread only."))

(defun ready-p (wm)
  "True when WM is managing, as far as river's answer to a sync can show: river
has not finished with it (a refused bind is answered unavailable), it is not
stopping, and it holds the layer shell."
  (and (wm-running-p wm)
       (wm-layer-shell wm)
       t))

(defmethod wl-callback-done ((callback ready-callback) serial)
  (declare (ignore serial))
  (let ((wm (ready-callback-wm callback)))
    (wayland-destroy callback)          ; wl-callback-destroy is broken (ISS-047)
    (when (ready-p wm)
      (funcall (wm-on-ready wm) wm))))

(defun request-ready (wm)
  "Ask river to answer, and call WM's on-ready function with WM once it has: it
has then processed the binds made before. On the WM thread only. Sent at once."
  (wl-display-sync (wm-display wm) (make-instance 'ready-callback :wm wm))
  (wl-display-flush (wm-display wm)))

;;; river_window_manager_v1

(defmethod river-window-manager-v1-unavailable ((manager river-window-manager-v1))
  (warn "river refused window management: is another window manager running?")
  (setf (wm-finished-p *wm*) t))

(defmethod river-window-manager-v1-finished ((manager river-window-manager-v1))
  (setf (wm-finished-p *wm*) t))

(defmethod river-window-manager-v1-manage-start ((manager river-window-manager-v1))
  ;; The protocol stalls without manage_finish, so send it even after an error.
  (unwind-protect (manage *wm*)
    (river-window-manager-v1-manage-finish manager)))

(defmethod river-window-manager-v1-render-start ((manager river-window-manager-v1))
  (unwind-protect (render *wm*)
    (river-window-manager-v1-render-finish manager)))

(defun application-acted ()
  "Note that what river reports now is an application's act (NOTE-ACTOR): a
window opened, closed or renamed, or a request its client made."
  (note-actor *wm* :application))

(defmethod river-window-manager-v1-window ((manager river-window-manager-v1) proxy)
  (application-acted)
  (let ((node (river-window-v1-get-node proxy (make-instance 'river-node-v1))))
    (announce-window *wm* proxy node)))

(defun record-session-lock (locked-p)
  "Record that river said the session is locked, when LOCKED-P, or unlocked. A
lock returns every seat to root, through the mailbox: a mode's keys are not live
under a lock (RSK-007). An unlock forgets every seat's sent focus: river cleared
each seat's keyboard."
  ;; Posts, unlike river_window_v1.closed: the drag session reads locked-p, and
  ;; the work belongs to the sequence the lock arrives in. What river does to the
  ;; keyboard does not wait for the mailbox.
  (let ((wm *wm*))
    (setf (wm-river-locked-p wm) locked-p)
    (if locked-p
        ;; as the event arrives: unlocked again before its time is up, the
        ;; attempt must not be found pending
        (setf (wm-lock-attempt wm) (lock-attempt-after (wm-lock-attempt wm) :locked))
        (mapc #'forget-sent-focus (wm-seats wm)))
    (post (wm-mailbox wm) (lambda ()
                            (setf (wm-locked-p wm) locked-p)
                            (when locked-p (leave-every-mode wm))))))

(defmethod river-window-manager-v1-session-locked ((manager river-window-manager-v1))
  (record-session-lock t))

(defmethod river-window-manager-v1-session-unlocked ((manager river-window-manager-v1))
  (record-session-lock nil))

(defmethod river-window-manager-v1-output ((manager river-window-manager-v1) proxy)
  (setf (wm-outputs *wm*) (append (wm-outputs *wm*) (list (make-output proxy)))))

(defmethod river-window-manager-v1-seat ((manager river-window-manager-v1) proxy)
  (setf (wm-seats *wm*) (append (wm-seats *wm*) (list (make-seat proxy)))))

;;; river_window_v1

(defun window-of (proxy)
  (find proxy (wm-windows *wm*) :key #'window-proxy))

(defmethod river-window-v1-closed ((proxy river-window-v1))
  (application-acted)
  (setf (window-closed-p (window-of proxy)) t))

(defmethod river-window-v1-dimensions ((proxy river-window-v1) width height)
  (window-sized *wm* (window-of proxy) width height))

;;; The least extent the client will take, in logical pixels of its content, sent
;;; when it is new and again whenever it changes its mind (a font zoom, a mode
;;; switch). Zero on an axis is no preference, and indistinguishable from not
;;; having said yet. Max is the same event and nothing reads it yet: a client that
;;; refuses to grow is where it will be wanted (IMP-091).

(defmethod river-window-v1-dimensions-hint ((proxy river-window-v1) min-width
                                            min-height max-width max-height)
  (declare (ignore max-width max-height))
  (let ((window (window-of proxy)))
    (setf (window-min-width window) min-width
          (window-min-height window) min-height)))

;;; A dialog, a file picker or the like names the window it belongs to: with the window
;;; itself when it has one by then, and again on a change; a null parent is none.

(defmethod river-window-v1-parent ((proxy river-window-v1) parent)
  (setf (window-parent (window-of proxy)) (and parent (window-of parent))))

;;; Title and app id arrive as events; they request no manage sequence, as
;;; river follows each event with one. A null title arrives as NIL.

;;; River sends the identifier once, right after it announces the window and
;;; before the sequence's manage_start (design § The identifier); the slot is
;;; written once and never again.

(defmethod river-window-v1-identifier ((proxy river-window-v1) identifier)
  (setf (window-identifier (window-of proxy)) identifier))

;;; River sends the client's pid the same way, and calls it unreliable: racy
;;; through pid reuse, and possibly shared by several windows. 0 (an Xwayland
;;; client that sets none) or a negative value is none.

(defmethod river-window-v1-unreliable-pid ((proxy river-window-v1) pid)
  (setf (window-pid (window-of proxy)) (and (plusp pid) pid)))

(defmethod river-window-v1-title ((proxy river-window-v1) title)
  (application-acted)
  (setf (window-title (window-of proxy)) title))

(defmethod river-window-v1-app-id ((proxy river-window-v1) app-id)
  (application-acted)
  (setf (window-app-id (window-of proxy)) app-id))

;;; An activation is only recorded. River sends it at once, inside a manage
;;; sequence or not, and follows it with one, which acts on it.

(defmethod river-activation-manager-v1-activation-requested
    ((proxy river-activation-manager-v1) window-proxy token)
  (application-acted)
  (window-activation-requested *wm* (window-of window-proxy) token))

;;; The four zoom requests a client makes; they request no manage sequence, as
;;; river follows each with one. The fullscreen request's output hint is
;;; ignored: the window stays on its output.

(defmethod river-window-v1-fullscreen-requested ((proxy river-window-v1) output)
  (declare (ignore output))
  (application-acted)
  (client-requests *wm* (window-of proxy) :fullscreen t))

(defmethod river-window-v1-exit-fullscreen-requested ((proxy river-window-v1))
  (application-acted)
  (client-requests *wm* (window-of proxy) :fullscreen nil))

;;; Maximise is honoured only while *CLIENT-MAXIMIZE* is true; otherwise the
;;; request is dropped, changing no flag and clearing no mark.

(defmethod river-window-v1-maximize-requested ((proxy river-window-v1))
  (when *client-maximize*
    (application-acted)
    (client-requests *wm* (window-of proxy) :maximized t)))

(defmethod river-window-v1-unmaximize-requested ((proxy river-window-v1))
  (when *client-maximize*
    (application-acted)
    (client-requests *wm* (window-of proxy) :maximized nil)))

;;; The request is made once and not kept: nothing minimises the window again after
;;; it is restored (DEC-336). *CLIENT-MAXIMIZE* has no say in it. It moves keyboards,
;;; so it posts, and the display it reads is the one the commands queued before it
;;; leave. Before the window's adoption it writes a flag of the window alone, and at
;;; once: a restore, which runs before the mailbox, drops it.

(defmethod river-window-v1-minimize-requested ((proxy river-window-v1))
  (application-acted)
  (let ((window (window-of proxy)))
    (if (window-new-p window)
        (client-minimises *wm* window)
        (post (wm-mailbox *wm*) (lambda () (client-minimises *wm* window))))))

;;; A seat and an output each name the wl global they stand for.

(defun bind-by-name (name class)
  "A new proxy of CLASS bound to the global NAME by the session's binder, or NIL."
  (let ((binder (wm-global-binder *wm*)))
    (and binder (funcall binder name class))))

;;; river_output_v1

(defun output-of (proxy)
  (find proxy (wm-outputs *wm*) :key #'output-proxy))

(defmethod river-output-v1-position ((proxy river-output-v1) x y)
  (let ((output (output-of proxy)))
    (setf (output-x output) x
          (output-y output) y)))

(defmethod river-output-v1-dimensions ((proxy river-output-v1) width height)
  (let ((output (output-of proxy)))
    (setf (output-width output) width
          (output-height output) height)))

(defmethod river-output-v1-removed ((proxy river-output-v1))
  (let ((output (output-of proxy)))
    ;; River ended fullscreen on OUTPUT: a window informed :fullscreen is now
    ;; :fullscreen-lost. Recorded before OUTPUT leaves WM's outputs, since
    ;; afterwards LAID-OUT-OUTPUT names a survivor (DEC-157).
    (record-lost-fullscreen *wm* output)
    (let ((layer-output (output-layer-output output)))
      (when layer-output
        (river-layer-shell-output-v1-destroy layer-output)))
    (let ((wl-output (output-wl-output output)))
      (when wl-output
        (release-proxy wl-output 3 #'wl-output-release)))
    (setf (wm-outputs *wm*) (remove output (wm-outputs *wm*))))
  (river-output-v1-destroy proxy))

(defmethod river-output-v1-wl-output ((proxy river-output-v1) name)
  (let ((output (output-of proxy)))
    (when output
      (setf (output-wl-output output) (bind-by-name name 'described-wl-output)))))

;;; wl_output: what tells one display from another. The facts wait on the proxy
;;; for done, which also ends a change of geometry or mode, so only a new or
;;; changed identity asks for a manage sequence.

(defmethod wl-output-name ((proxy described-wl-output) name)
  (setf (pending-connector proxy) name))

(defmethod wl-output-description ((proxy described-wl-output) description)
  (setf (pending-description proxy) description))

(defmethod wl-output-done ((proxy described-wl-output))
  (let ((output (find proxy (wm-outputs *wm*) :key #'output-wl-output))
        (identity (display-identity (pending-connector proxy)
                                    (pending-description proxy))))
    (when (and output (not (same-identity-p identity (output-identity output))))
      (setf (output-identity output) identity)
      (unless (wm-stopping *wm*)
        (send-manage-dirty *wm*)))))

;;; river_layer_shell_output_v1: river follows the area with a manage
;;; sequence, which lays windows out in it.

(defmethod river-layer-shell-output-v1-non-exclusive-area
    ((proxy river-layer-shell-output-v1) x y width height)
  (let ((output (find proxy (wm-outputs *wm*) :key #'output-layer-output)))
    (when output
      (setf (output-non-exclusive-area output) (rect x y width height)))))

;;; river_workspace_v1: only activation is offered (IMP-062), so the other
;;; requests keep the generated no-ops.

(defmethod river-workspace-v1-activate-requested ((proxy river-workspace-v1))
  (let ((work (activation-work *wm* proxy)))
    (when work (post (wm-mailbox *wm*) work))))

;;; river_seat_v1

(defun seat-of (proxy)
  (find proxy (wm-seats *wm*) :key #'seat-proxy))

(defmethod river-seat-v1-removed ((proxy river-seat-v1))
  ;; Mark the seat and destroy nothing: reconcile destroys its bindings and
  ;; reap-removed-seats its proxy, the only request river honours on a removed
  ;; seat (DEC-007).
  (let ((seat (seat-of proxy)))
    (when seat
      (mark-seat-removed seat))))

(defmethod river-seat-v1-wl-seat ((proxy river-seat-v1) name)
  ;; Acts directly, not posted: the wl_seat's capabilities event follows at once
  ;; and must find its seat.
  (let ((seat (seat-of proxy)))
    (when seat
      (setf (seat-wl-seat seat) (bind-by-name name 'wl-seat)))))

(defmethod river-seat-v1-pointer-position ((proxy river-seat-v1) x y)
  ;; Posts, like the xkb-seat handlers: the seat changes only on the WM thread.
  ;; A proxy no seat holds posts nothing.
  (let ((seat (seat-of proxy)))
    (when seat
      (post (wm-mailbox *wm*) (lambda () (setf (seat-pointer-position seat) (cons x y)))))))

(defmethod river-seat-v1-window-interaction ((proxy river-seat-v1) window-proxy)
  ;; Posts, like the xkb-seat handlers: a click changes the seat only on the WM
  ;; thread. A proxy no seat or window holds posts nothing.
  (let ((seat (seat-of proxy)) (window (window-of window-proxy)))
    (when (and seat window)
      (post (wm-mailbox *wm*) (lambda () (click-focus seat window))))))

(defmethod river-seat-v1-shell-surface-interaction ((proxy river-seat-v1) surface-proxy)
  ;; Posts, like window_interaction: a press changes the seat only on the WM
  ;; thread. River names at most one surface per seat per manage sequence, and
  ;; the manage sequence resolves the name against the frame it hit tested
  ;; (ACT-ON-PRESSES). The clock is read here, when the press arrives: a slow
  ;; sequence does not stretch the time between two. A proxy no seat holds posts
  ;; nothing.
  (let ((seat (seat-of proxy))
        (instant (motion-instant)))
    (when seat
      (post (wm-mailbox *wm*) (lambda () (record-press seat surface-proxy instant))))))

(defmethod river-seat-v1-op-delta ((proxy river-seat-v1) dx dy)
  ;; Posts, like pointer_position: the drag steps only on the WM thread. A
  ;; proxy no seat holds posts nothing.
  (let ((seat (seat-of proxy)))
    (when seat
      (post (wm-mailbox *wm*) (lambda () (drag-step seat dx dy))))))

(defmethod river-seat-v1-op-release ((proxy river-seat-v1))
  ;; The clock is read here, as for the press on a bar that the release ends.
  (let ((seat (seat-of proxy))
        (instant (motion-instant)))
    (when seat
      (post (wm-mailbox *wm*) (lambda () (drag-finish seat instant))))))

;;; wl_seat and wl_pointer: the seat's own chrome pointer.

(defmethod wl-seat-capabilities ((proxy wl-seat) capabilities)
  ;; A bitfield argument arrives unmarshalled as (bits . keywords). The pointer
  ;; bookkeeping is direct; the retire posts, since chrome state changes only
  ;; inside a manage sequence, in river's order.
  (let ((seat (find proxy (wm-seats *wm*) :key #'seat-wl-seat)))
    (when seat
      (if (member :pointer (cdr capabilities))
          (take-chrome-pointer seat)
          (when (release-chrome-pointer seat)
            (post (wm-mailbox *wm*) (lambda () (retire-chrome-pointer seat))))))))

(defmethod wl-pointer-enter ((pointer chrome-pointer) serial surface x y)
  ;; Acts directly, not posted: the pointer's own bookkeeping, read by its next
  ;; event and by a button press's posted work.
  (declare (ignore serial))
  (setf (chrome-pointer-surface pointer) surface
        (chrome-pointer-position pointer) (cons x y)))

(defmethod wl-pointer-motion ((pointer chrome-pointer) time x y)
  ;; Acts directly, as enter: the position is the pointer's own bookkeeping.
  (declare (ignore time))
  (setf (chrome-pointer-position pointer) (cons x y)))

(defmethod wl-pointer-leave ((pointer chrome-pointer) serial surface)
  ;; Surface and position clear directly; the retire posts, since chrome state
  ;; changes only inside a manage sequence, in river's order.
  (declare (ignore serial surface))
  (setf (chrome-pointer-surface pointer) nil
        (chrome-pointer-position pointer) nil)
  (let ((seat (find pointer (wm-seats *wm*) :key #'seat-wl-pointer)))
    (when seat
      (post (wm-mailbox *wm*) (lambda () (retire-chrome-pointer seat))))))

(defmethod wl-pointer-button ((pointer chrome-pointer) serial time button state)
  ;; The clock is read here, as for river's shell_surface_interaction; the change
  ;; posts, since chrome state changes only inside a manage sequence, in river's
  ;; order. A pointer no seat holds posts nothing.
  (declare (ignore serial time))
  (let ((seat (find pointer (wm-seats *wm*) :key #'seat-wl-pointer))
        (pressed-p (eq :pressed (cdr state)))
        (surface (chrome-pointer-surface pointer))
        (position (chrome-pointer-position pointer))
        (instant (motion-instant)))
    (when seat
      (post (wm-mailbox *wm*)
            (lambda ()
              (chrome-button seat button pressed-p surface position instant))))))

;;; wl_buffer: river no longer reads a chrome buffer.

(defmethod wl-buffer-release ((proxy wl-buffer)) (release-buffer *wm* proxy))

;;; river_xkb_binding_v1, river_pointer_binding_v1 and river_axis_binding_v1
;;;
;;; Of a key's or a button's events, only pressed is handled: released and
;;; stop_repeat keep the generated no-ops (DEC-010: a drag ends on op_release,
;;; never on a binding's released).

(defun post-work (work)
  "Post WORK, a binding's, to the mailbox; nothing when it is NIL, as for a
binding no seat holds or a designator with no target."
  (when work (post (wm-mailbox *wm*) work)))

(defmethod river-xkb-binding-v1-pressed ((proxy river-xkb-binding-v1))
  (post-work (press-binding *wm* proxy)))

(defmethod river-pointer-binding-v1-pressed ((proxy river-pointer-binding-v1))
  (post-work (press-binding *wm* proxy)))

(defmethod river-axis-binding-v1-delta ((proxy river-axis-binding-v1) value value120)
  (post-work (scroll-binding *wm* proxy value value120)))

(defmethod river-axis-binding-v1-stop ((proxy river-axis-binding-v1))
  (stop-scroll proxy))

;;; river_xkb_bindings_seat_v1
;;;
;;; Each handler posts work for the WM thread and changes no seat state, as
;;; pressed does. A proxy no seat holds posts nothing.

(defun xkb-seat-of (proxy)
  (find proxy (wm-seats *wm*) :key #'seat-xkb-seat))

(defmethod river-xkb-bindings-seat-v1-ate-unbound-key ((proxy river-xkb-bindings-seat-v1))
  (let ((seat (xkb-seat-of proxy)))
    (when seat (post (wm-mailbox *wm*) (lambda () (unbound-key seat))))))

(defmethod river-xkb-bindings-seat-v1-modifiers-update ((proxy river-xkb-bindings-seat-v1) old new)
  (declare (ignore old))
  ;; A bitfield argument arrives unmarshalled as (bits . keywords).
  (let ((seat (xkb-seat-of proxy))
        (bits (car new)))
    (when seat (post (wm-mailbox *wm*) (lambda () (modifiers-changed seat bits))))))

;;; ext_idle_notification_v1
;;;
;;; River follows neither event with a manage sequence, and the feed publishes in
;;; one, so each asks for it. A proxy no seat holds changes nothing.

(defun idleness-changed (proxy idle-p instant)
  "Record that the seat whose idle notification is PROXY is idle, when IDLE-P, or
not, since INSTANT, and ask for the sequence that publishes it."
  (let ((seat (find proxy (wm-seats *wm*) :key #'seat-idle-notification)))
    (when seat
      (record-idleness seat idle-p instant)
      (unless (wm-stopping *wm*)
        (send-manage-dirty *wm*)))))

(defmethod ext-idle-notification-v1-idled ((proxy ext-idle-notification-v1))
  ;; Idle since the last input, not since the timeout ran out.
  (idleness-changed proxy t (- (clock-instant) (idle-notification-timeout proxy))))

(defmethod ext-idle-notification-v1-resumed ((proxy ext-idle-notification-v1))
  (note-actor *wm* :user)
  (idleness-changed proxy nil (clock-instant)))

;;; river_layer_shell_seat_v1
;;;
;;; Each event records in the seat what river last said of its layer surfaces.
;;; Only these events write that slot. SEND-FOCUS does not clear it when it takes
;;; the keyboard from a non-exclusive surface: river then sends focus_none itself,
;;; in the next sequence, and it reports only a change of kind, so a second such
;;; surface that took the keyboard first would never set the slot again. While a
;;; layer surface holds the keyboard, SEND-FOCUS sends nothing until orrery's focus
;;; changes; focus_none makes it send the focus again. A proxy no seat holds
;;; changes nothing.

(defun layer-seat-of (proxy)
  (find proxy (wm-seats *wm*) :key #'seat-layer-seat))

(defun record-layer-focus (proxy kind)
  "Record KIND, :EXCLUSIVE, :NON-EXCLUSIVE or NIL, as the layer focus of the seat
whose layer-shell seat is PROXY; change nothing when no seat holds PROXY. A
surface that takes the keyboard leaves no window with it. With NIL forget the
seat's sent focus and leave its KEYBOARD-WINDOW: SETTLE-KEYBOARDS has accounted for
a window sent since the surface took the keyboard."
  (let ((seat (layer-seat-of proxy)))
    (when seat
      (setf (seat-layer-focus seat) kind)
      (if kind
          (setf (seat-keyboard-window seat) nil)
          (forget-sent-focus seat)))))

(defmethod river-layer-shell-seat-v1-focus-exclusive ((proxy river-layer-shell-seat-v1))
  (record-layer-focus proxy :exclusive))

(defmethod river-layer-shell-seat-v1-focus-non-exclusive ((proxy river-layer-shell-seat-v1))
  (record-layer-focus proxy :non-exclusive))

(defmethod river-layer-shell-seat-v1-focus-none ((proxy river-layer-shell-seat-v1))
  (record-layer-focus proxy nil))
