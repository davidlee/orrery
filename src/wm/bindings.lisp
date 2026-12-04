(in-package #:orrery.wm)

;;; The applier half of binding reconciliation, and the only code that
;;; creates, enables or destroys river binding objects. The decision itself is
;;; BINDING-OPERATIONS. See design § Reconciliation. DISABLE is unused until modes.
;;; Also the press side: BINDING-OF finds a binding's seat and key, and
;;; PRESS-BINDING turns a press into work for the mailbox. See design § Dispatch.

(defun reconcile-bindings (wm)
  "Make each seat of WM hold exactly the binding objects its active keymap
asks for. A seat with no keymap reconciles to the empty keymap."
  (dolist (seat (wm-seats wm))
    (let ((keymap (if (seat-keymap seat)
                      (symbol-value (seat-keymap seat))
                      (empty-keymap))))
      (loop for (op . key) in (binding-operations
                               (alexandria:hash-table-keys (seat-bindings seat))
                               (keymap-keys keymap))
            do (ecase op
                 (:destroy (river-xkb-binding-v1-destroy (gethash key (seat-bindings seat)))
                  (remhash key (seat-bindings seat)))
                 (:create (let ((binding (river-xkb-bindings-v1-get-xkb-binding
                                          (wm-xkb-bindings wm) (seat-proxy seat)
                                          (make-instance 'river-xkb-binding-v1)
                                          (key-keysym key) (key-modifiers key))))
                            (river-xkb-binding-v1-enable binding)
                            (setf (gethash key (seat-bindings seat)) binding))))))))

(defun binding-of (wm proxy)
  "The seat and key that binding object PROXY belongs to, or NIL. Searches
every seat's bindings; there are few, so no reverse table is kept."
  (dolist (seat (wm-seats wm))
    (maphash (lambda (key binding)
               (when (eq binding proxy)
                 (return-from binding-of (values seat key))))
             (seat-bindings seat))))

(defun press-binding (wm proxy)
  "Work for a press of PROXY: a thunk that runs the target its key has now in
its seat's active keymap, or NIL when the key has none."
  (multiple-value-bind (seat key) (binding-of wm proxy)
    (let ((target (and seat (seat-keymap seat)
                       (keymap-lookup (symbol-value (seat-keymap seat)) key))))
      (when target
        (lambda () (run-target seat key target))))))

(defun run-target (seat key target)
  "Run TARGET for a press of KEY on SEAT, with *SEAT* bound, unless SEAT has
been removed since."
  (unless (seat-removed-p seat)
    (ecase (target-kind target)
      (:command (let ((*seat* seat)) (funcall target)))
      (:keymap (warn "orrery: ~A is bound to keymap ~S; modes are not supported yet."
                     (key-string key) target)))))
