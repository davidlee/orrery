(in-package #:orrery.wm)

;;; The applier half of binding reconciliation, and the only code that
;;; creates, enables or destroys river binding objects. The decision itself is
;;; BINDING-OPERATIONS, over triggers: what river binds for a designator
;;; (DESIGNATOR-TRIGGER). Creating and destroying dispatch on the trigger's
;;; type here and nowhere else (DEC-114). See design § One binding table, one
;;; reconcile step.
;;; Also the press side: BINDING-OF finds a binding's seat and trigger, and
;;; PRESS-BINDING and SCROLL-BINDING turn a press and a scroll into work for the
;;; mailbox. See design § Dispatch.

(defvar *scroll-threshold* 30
  "How far a touchpad scrolls for one step of a wheel binding, in the distance
wl_pointer.axis reports. A mouse wheel steps once a notch, whatever this is.")

(defvar *scroll-cooldown* 150
  "Milliseconds after a step of a wheel binding in which its scrolling is dropped.")

(defclass axis-binding (river-axis-binding-v1)
  ((scroll :initform (make-scroll) :accessor axis-binding-scroll
           :documentation "Its SCROLL: how far it is towards its next step."))
  (:documentation "River's binding of one SCROLL-AXIS."))

(defgeneric make-binding-object (trigger seat wm)
  (:documentation
   "Create and enable TRIGGER's river binding object for SEAT."))

(defmethod make-binding-object ((key key) seat wm)
  (let ((binding (river-xkb-bindings-v1-get-xkb-binding
                  (wm-xkb-bindings wm) (seat-proxy seat)
                  (make-instance 'river-xkb-binding-v1)
                  (key-keysym key) (key-modifiers key))))
    (river-xkb-binding-v1-enable binding)
    binding))

(defmethod make-binding-object ((button button) seat wm)
  (let ((binding (river-seat-v1-get-pointer-binding
                  (seat-proxy seat) (make-instance 'river-pointer-binding-v1)
                  (button-code button) (button-modifiers button))))
    (river-pointer-binding-v1-enable binding)
    binding))

(defmethod make-binding-object ((axis scroll-axis) seat wm)
  (let ((binding (river-axis-bindings-v1-get-axis-binding
                  (wm-axis-bindings wm) (seat-proxy seat)
                  (make-instance 'axis-binding)
                  (scroll-axis-orientation axis) (scroll-axis-modifiers axis))))
    (river-axis-binding-v1-enable binding)
    binding))

(defgeneric destroy-binding-object (object)
  (:documentation "Destroy OBJECT, a river binding object."))

(defmethod destroy-binding-object ((object river-xkb-binding-v1))
  (river-xkb-binding-v1-destroy object))

(defmethod destroy-binding-object ((object river-pointer-binding-v1))
  (river-pointer-binding-v1-destroy object))

(defmethod destroy-binding-object ((object river-axis-binding-v1))
  (river-axis-binding-v1-destroy object))

(defun bindable-triggers (wm keymap)
  "The triggers of KEYMAP that the river WM is connected to can bind: no
SCROLL-AXIS when it does not offer river_axis_bindings_v1, as stock river does not."
  (let ((triggers (keymap-triggers keymap)))
    (if (wm-axis-bindings wm)
        triggers
        (remove-if #'scroll-axis-p triggers))))

(defun live-keymap (wm seat)
  "The keymap SEAT's presses run in now: its active keymap, cut to the binds that
stay live under a lock (KEYMAP-WHILE-LOCKED) while river says the session is
locked. River's word, not WM-LOCKED-P, which follows through the mailbox: a press
river sends after its lock event runs nothing unmarked (RSK-007)."
  (let ((keymap (seat-active-keymap seat)))
    (if (wm-river-locked-p wm) (keymap-while-locked keymap) keymap)))

(defun name-unbound-wheels (wm)
  "When river offers no river_axis_bindings_v1, warn of the wheels the seats'
LIVE-KEYMAPs bind, which BINDABLE-TRIGGERS leaves out: those not yet named on
this connection, and nothing when there are none. The slot is written before the
warning."
  (unless (wm-axis-bindings wm)
    (let ((wheels (unnamed-wheels (mapcar (lambda (seat) (live-keymap wm seat))
                                          (wm-seats wm))
                                  (wm-wheels-named wm))))
      (when wheels
        (setf (wm-wheels-named wm) (append (wm-wheels-named wm) wheels))
        (warn "orrery: river offers no river_axis_bindings_v1, so these wheel ~
               bindings are left out: ~{~A~^, ~}."
              (mapcar #'key-string wheels))))))

(defun reconcile-bindings (wm)
  "Make each seat of WM hold exactly the binding objects its LIVE-KEYMAP asks
for: under a lock, only the marked keys are bound, so the others reach the lock
screen. A seat with no keymap reconciles to the empty keymap. Wheels river cannot
bind are named (NAME-UNBOUND-WHEELS)."
  (name-unbound-wheels wm)
  (dolist (seat (wm-seats wm))
    (let ((live (alexandria:hash-table-keys (seat-bindings seat)))
          (desired (bindable-triggers wm (live-keymap wm seat))))
      (loop for (op . trigger) in (binding-operations live desired)
            do (ecase op
                 (:destroy
                  (destroy-binding-object
                   (gethash trigger (seat-bindings seat)))
                  (remhash trigger (seat-bindings seat)))
                 (:create
                  (setf (gethash trigger (seat-bindings seat))
                        (make-binding-object trigger seat wm))))))))

(defun binding-of (wm proxy)
  "The seat and trigger that binding object PROXY belongs to, or NIL. Searches
every seat's bindings; there are few, so no reverse table is kept."
  (dolist (seat (wm-seats wm))
    (maphash (lambda (trigger binding)
               (when (eq binding proxy)
                 (return-from binding-of (values seat trigger))))
             (seat-bindings seat))))

(defun press-work (wm seat designator)
  "Work for a press of DESIGNATOR on SEAT of WM: a thunk that runs the target it
has now in the seat's LIVE-KEYMAP, or NIL when it has none. A target that
signals a serious condition is stopped and reported once (CALL-UNIT), naming its
designator and target, and does not escape the thunk: one broken binding must
not take the mailbox worker down with it (IMP-012). See RUN-TARGET for the units."
  (let ((target (keymap-lookup (live-keymap wm seat) designator)))
    (when target
      (lambda () (run-target seat target designator)))))

(defun press-label (designator target)
  "The name of the unit TARGET, bound to DESIGNATOR, runs in: built on every press,
so it is one bounded line (BOUNDED-LINE)."
  (bounded-line "~A is bound to ~S" (key-string designator) target))

(defun press-binding (wm proxy)
  "The PRESS-WORK of a press of PROXY, a key's or a button's binding object, or
NIL when no seat holds it."
  (multiple-value-bind (seat designator) (binding-of wm proxy)
    (when seat (press-work wm seat designator))))

(defun scroll-binding (wm proxy value value120)
  "Note in PROXY, an AXIS-BINDING, that river reports VALUE and VALUE120 scrolled.
The PRESS-WORK of the wheel scrolled when that makes a step (SCROLL-BY), or NIL."
  (multiple-value-bind (seat axis) (binding-of wm proxy)
    (when seat
      (multiple-value-bind (scroll step)
          (scroll-by (axis-binding-scroll proxy) value value120 (motion-instant)
                     :threshold *scroll-threshold* :cooldown *scroll-cooldown*)
        (setf (axis-binding-scroll proxy) scroll)
        (when step
          (press-work wm seat (scroll-axis-wheel axis step)))))))

(defun stop-scroll (proxy)
  "Note in PROXY, an AXIS-BINDING, that its scrolling has stopped."
  (setf (axis-binding-scroll proxy) (scroll-stopped (axis-binding-scroll proxy))))

(defvar *press* nil
  "The key, button or wheel whose binding is running its target, or NIL.")

(defun run-target (seat target designator)
  "Run TARGET for a press of DESIGNATOR on SEAT, unless SEAT
has been removed since. TARGET runs with *SEAT* and *PRESS* bound. A one-shot
mode ends first, so a command may enter another mode (DEC-054); a keymap target
becomes SEAT's mode. The end of a one-shot mode is one unit, and TARGET another,
run only when the first committed: a target that fails leaves the mode ended and
the WM as it was before the target (DEC-441)."
  (unless (seat-removed-p seat)
    (when (or (not (leaves-on-command-p (seat-mode-keymap seat)))
              (call-unit "leaving a one-shot mode"
                         (lambda () (leave-mode seat) t)
                         :actor :user))
      (call-unit (press-label designator target)
                 (lambda ()
                   (ecase (target-kind target)
                     (:keymap (enter-mode seat target))
                     (:command (let ((*seat* seat) (*press* designator))
                                 (multiple-value-call #'apply (target-call target))))))
                 :actor :user))))

;;; The bindings-seat: one river_xkb_bindings_seat_v1 per live seat, which
;;; eats unbound keys in a mode and reports watched modifiers. See design
;;; § The bindings-seat.

(defun reconcile-xkb-seats (wm)
  "For each live seat of WM: make its bindings-seat if it has none, then apply
the modifier mask its mode and running drag ask for, eating its mode asks for,
and the seed of a press that started a drag."
  (dolist (seat (live-seats wm))
    (ensure-protocol-object (seat-xkb-seat seat)
        (xkb-seat (make-instance 'river-xkb-bindings-seat-v1))
      (river-xkb-bindings-v1-get-seat (wm-xkb-bindings wm) xkb-seat (seat-proxy seat)))
    (let ((mode (seat-mode-keymap seat)))
      (apply-xkb-state seat
                       (logior (watched-modifiers mode (seat-active-keymap seat))
                               (drag-watched-modifiers (seat-drag seat)))
                       (and mode (keymap-eats-p mode)))
      (seed-pressed-modifiers seat))))

;;; The cursor theme: one river_seat_v1 request per seat, sent when the theme a
;;; seat was last sent differs from *CURSOR-THEME*. See design § Cursor theme.

(defun reconcile-cursor-themes (wm)
  "Send each live seat of WM the cursor theme *CURSOR-THEME* asks for, once per
value: a seat whose slot holds the theme is skipped, and the slot is written
before the request, so a failed send is not tried again. A seat bound below
*XCURSOR-THEME-SINCE* would marshal an opcode river does not know, so warn and
send nothing, once. A NIL theme sends nothing: river keeps what it has."
  (dolist (seat (wm-seats wm))
    (unless (or (seat-removed-p seat)
                (equal (seat-sent-cursor-theme seat) *cursor-theme*))
      (let ((theme *cursor-theme*))
        (setf (seat-sent-cursor-theme seat) theme)
        (when theme
          (if (version-at-least-p (seat-proxy seat) *xcursor-theme-since*)
              (river-seat-v1-set-xcursor-theme (seat-proxy seat)
                                               (car theme) (cdr theme))
              (warn "orrery: river_seat_v1 is version ~D here, and ~
                     set_xcursor_theme is since ~D: the cursor theme is not sent."
                    (version (seat-proxy seat)) *xcursor-theme-since*)))))))

(defun cancel-eating (wm)
  "Send the eat cancel for each live seat of WM that has eating armed, through
APPLY-XKB-STATE, which clears EATING-P before it sends: so a caller must not
clear it first, and a failed send is not tried again. Each seat is contained
on its own (RUN-CONTAINED): a failed send is reported to the sink, and every
other armed seat still gets its cancel."
  (run-contained
   "a seat's eat cancel"
   (mapcar (lambda (seat)
             (lambda () (apply-xkb-state seat (seat-watched seat) nil)))
           (remove-if-not (lambda (seat)
                            (and (seat-eating-p seat) (not (seat-removed-p seat))))
                          (wm-seats wm)))))

(defun seed-pressed-modifiers (seat)
  "Seed SEAT's modifier state with the button press that started a drag, and
consume the seed. Runs after APPLY-XKB-STATE has applied its mask, so the seed
is read only within the mask the watch now covers: KNOWN gains the whole mask,
MODIFIERS takes the seed's bits inside it (named down, the rest of the mask
up), bits outside it untouched; then the slot is cleared."
  (let ((pressed (seat-pressed-modifiers seat)))
    (when pressed
      (let ((mask (seat-watched seat)))
        (setf (seat-known seat) (logior (seat-known seat) mask)
              (seat-modifiers seat) (logior (logand (seat-modifiers seat)
                                                    (lognot mask))
                                            (logand pressed mask))
              (seat-pressed-modifiers seat) nil)))))

(defun apply-xkb-state (seat mask eats-p)
  "Bring SEAT's bindings-seat to watch MASK and to eat the next key when EATS-P.
Sends modifiers_watch only when MASK differs from the mask last sent, narrowing
KNOWN to it, and the eat request EAT-REQUEST asks for. Each slot is written
before its request, so a failed send is not tried again. EATING-P is read to
choose the eat request and written before it is sent, so a caller must not
clear it first: cancel eating with (APPLY-XKB-STATE SEAT (SEAT-WATCHED SEAT) NIL)."
  (let ((xkb-seat (seat-xkb-seat seat)))
    (unless (eql mask (seat-watched seat))
      (setf (seat-watched seat) mask
            (seat-known seat) (logand (seat-known seat) mask))
      (river-xkb-bindings-seat-v1-modifiers-watch xkb-seat mask))
    (let ((request (eat-request eats-p (seat-eating-p seat))))
      (setf (seat-eating-p seat) eats-p)
      (ecase request
        (:ensure (river-xkb-bindings-seat-v1-ensure-next-key-eaten xkb-seat))
        (:cancel (river-xkb-bindings-seat-v1-cancel-ensure-next-key-eaten xkb-seat))
        ((nil))))))
