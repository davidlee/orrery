(in-package #:orrery.wm)

;;; The applier half of binding reconciliation, and the only code that
;;; creates, enables or destroys river binding objects. The decision itself is
;;; BINDING-OPERATIONS. Creating and destroying dispatch on the designator's
;;; type here and nowhere else (DEC-114). See design § One binding table, one
;;; reconcile step.
;;; Also the press side: BINDING-OF finds a binding's seat and designator, and
;;; PRESS-BINDING turns a press into work for the mailbox. See design
;;; § Dispatch.

(defgeneric make-binding-object (designator seat wm)
  (:documentation
   "Create and enable DESIGNATOR's river binding object for SEAT."))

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

(defgeneric destroy-binding-object (object)
  (:documentation "Destroy OBJECT, a river binding object."))

(defmethod destroy-binding-object ((object river-xkb-binding-v1))
  (river-xkb-binding-v1-destroy object))

(defmethod destroy-binding-object ((object river-pointer-binding-v1))
  (river-pointer-binding-v1-destroy object))

(defun reconcile-bindings (wm)
  "Make each seat of WM hold exactly the binding objects its active keymap
asks for. A seat with no keymap reconciles to the empty keymap."
  (dolist (seat (wm-seats wm))
    (let ((live (alexandria:hash-table-keys (seat-bindings seat)))
          (desired (keymap-keys (seat-active-keymap seat))))
      (loop for (op . designator) in (binding-operations live desired)
            do (ecase op
                 (:destroy
                  (destroy-binding-object
                   (gethash designator (seat-bindings seat)))
                  (remhash designator (seat-bindings seat)))
                 (:create
                  (setf (gethash designator (seat-bindings seat))
                        (make-binding-object designator seat wm))))))))

(defun binding-of (wm proxy)
  "The seat and designator, a key or a button, that binding object PROXY
belongs to, or NIL. Searches every seat's bindings; there are few, so no reverse
table is kept."
  (dolist (seat (wm-seats wm))
    (maphash (lambda (designator binding)
               (when (eq binding proxy)
                 (return-from binding-of (values seat designator))))
             (seat-bindings seat))))

(defun press-binding (wm proxy)
  "Work for a press of PROXY: a thunk that runs the target its designator has
now in its seat's active keymap, or NIL when it has none. A target that signals
an error is reported as a warning naming its designator and target, and does
not escape the thunk: one broken binding must not take the mailbox worker down
with it (IMP-012). Only ERROR is caught, as in RUN-CONTAINED: a
storage-condition is a spent heap, not a broken binding."
  (multiple-value-bind (seat designator) (binding-of wm proxy)
    (let ((target (and seat
                       (keymap-lookup (seat-active-keymap seat) designator))))
      (when target
        (lambda ()
          (handler-case (run-target seat target designator)
            (error (condition)
              (warn "orrery: ~S is bound to ~S, which failed: ~A"
                    (key-string designator) target condition))))))))

(defvar *press* nil
  "The key or button whose binding is running its target, or NIL.")

(defun run-target (seat target designator)
  "Run TARGET for a press of DESIGNATOR, a key or a button, on SEAT, unless SEAT
has been removed since. TARGET runs with *SEAT* and *PRESS* bound. A one-shot
mode ends first, so a command may enter another mode (DEC-054); a keymap target
becomes SEAT's mode."
  (unless (seat-removed-p seat)
    (when (leaves-on-command-p (seat-mode-keymap seat))
      (leave-mode seat))
    (ecase (target-kind target)
      (:keymap (enter-mode seat target))
      (:command (let ((*seat* seat) (*press* designator)) (funcall target))))))

;;; The bindings-seat: one river_xkb_bindings_seat_v1 per live seat, which
;;; eats unbound keys in a mode and reports watched modifiers. See design
;;; § The bindings-seat.

(defun reconcile-xkb-seats (wm)
  "For each live seat of WM: make its bindings-seat if it has none, then apply
the modifier mask and eating its mode asks for. The bindings-seat is stored
before get_seat is sent, so a failed send is never followed by a second
get_seat on a live seat. A removed seat is skipped: its bindings-seat is inert,
and REAP-REMOVED-SEATS destroys it."
  (dolist (seat (wm-seats wm))
    (unless (seat-removed-p seat)
      (unless (seat-xkb-seat seat)
        (let ((xkb-seat (make-instance 'river-xkb-bindings-seat-v1)))
          (setf (seat-xkb-seat seat) xkb-seat)
          (river-xkb-bindings-v1-get-seat (wm-xkb-bindings wm) xkb-seat
                                          (seat-proxy seat))))
      (let ((mode (seat-mode-keymap seat)))
        (apply-xkb-state seat
                         (watched-modifiers mode (seat-active-keymap seat))
                         (and mode (keymap-eats-p mode)))))))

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
on its own (RUN-CONTAINED): a failed send is reported as a warning, and every
other armed seat still gets its cancel."
  (run-contained
   (mapcar (lambda (seat)
             (lambda () (apply-xkb-state seat (seat-watched seat) nil)))
           (remove-if-not (lambda (seat)
                            (and (seat-eating-p seat) (not (seat-removed-p seat))))
                          (wm-seats wm)))))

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
