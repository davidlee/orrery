(in-package #:orrery.wm)

;;; The applier half of binding reconciliation, and the only code that
;;; creates, enables or destroys river binding objects. The decision itself is
;;; BINDING-PLAN. See design § Reconciliation. DISABLE is unused until modes.

(defun reconcile-bindings (wm)
  "Make each seat of WM hold exactly the binding objects its active keymap
asks for. A seat with no keymap reconciles to the empty keymap."
  (dolist (seat (wm-seats wm))
    (let ((keymap (if (seat-keymap seat)
                      (symbol-value (seat-keymap seat))
                      (empty-keymap))))
      (loop for (op . key) in (binding-plan (alexandria:hash-table-keys (seat-bindings seat))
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
