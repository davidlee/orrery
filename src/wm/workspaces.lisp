(in-package #:orrery.wm)

;;; Workspaces: the contexts, published to bars over river-workspace-v1
;;; (IMP-062). river re-exports them as ext-workspace-v1, which bars such as
;;; noctalia and waybar read. One group holds every output; each context is one
;;; workspace, in sequence order, labelled by its name or else its 1-based
;;; position, active when current. Only activation is offered: a bar's
;;; activate request switches to the context.
;;;
;;;   contexts ─DESIRED-WORKSPACES─▶ specs ─PUBLISH-WORKSPACES─▶ requests
;;;                                   (each sent spec is kept, so only
;;;                                    what changed is sent again)

(defstruct (workspace-spec (:constructor workspace-spec (context name coordinate active-p)))
  "What a bar shows of one context."
  (context nil :read-only t)
  (name "" :read-only t)
  (coordinate nil :read-only t)         ; its 1-based place in the sequence
  (active-p nil :read-only t))

(defun desired-workspaces (sequence current)
  "One spec per context of SEQUENCE, in order: named by its name or its 1-based
position, active when it is CURRENT."
  (loop for context in sequence
        for position from 1
        collect (workspace-spec context
                                (or (context-name context) (princ-to-string position))
                                position
                                (eq context current))))

(defstruct (workspace-group (:constructor make-workspace-group (proxy)))
  "The published group: its proxy, the outputs added to it, and one (PROXY .
SPEC) per published workspace, in creation order, SPEC as last sent."
  (proxy nil :read-only t)
  (outputs '())
  (workspaces '()))

(defun u32-array (value)
  "VALUE as a Wayland array of one uint32, in host byte order: little-endian
on every system the flake builds for."
  (let ((octets (make-array 4 :element-type '(unsigned-byte 8))))
    (dotimes (index 4 octets)
      (setf (aref octets index) (ldb (byte 8 (* 8 index)) value)))))

(defun reconcile-workspaces (wm)
  "Publish WM's contexts as workspaces, when WM has the workspace manager: make
the group once, add the outputs it lacks, then create, update and destroy
workspaces to match the contexts. Each object is stored before its request is
sent, so a failed send is not repeated."
  (let ((manager (wm-workspace-manager wm)))
    (when manager
      (let ((group (ensure-workspace-group wm manager)))
        (add-group-outputs group (wm-outputs wm))
        (publish-workspaces group (desired-workspaces (context-sequence wm)
                                                      (current-context wm)))))))

(defun ensure-workspace-group (wm manager)
  "WM's workspace group, made through MANAGER if there is none yet, with no
capabilities: a bar may not create workspaces."
  (ensure-protocol-object (wm-workspace-group wm)
      (group (make-workspace-group (make-instance 'river-workspace-group-v1)))
    (river-workspace-manager-v1-create-workspace-group manager (workspace-group-proxy group) '())))

(defun add-group-outputs (group outputs)
  "Add to GROUP each of OUTPUTS it lacks, and forget those no longer in
OUTPUTS: river takes a removed output out of the group itself."
  (setf (workspace-group-outputs group)
        (intersection (workspace-group-outputs group) outputs))
  (dolist (output outputs)
    (unless (member output (workspace-group-outputs group))
      (push output (workspace-group-outputs group))
      (river-workspace-group-v1-output-add (workspace-group-proxy group)
                                           (output-proxy output)))))

(defun published-entry (group context)
  "GROUP's (PROXY . SPEC) for CONTEXT, or NIL."
  (find context (workspace-group-workspaces group)
        :key (lambda (entry) (workspace-spec-context (cdr entry)))))

(defun publish-workspaces (group desired)
  "Destroy GROUP's workspaces whose context DESIRED lacks, then create or
update one for each spec of DESIRED."
  (dolist (entry (workspace-group-workspaces group))
    (unless (find (workspace-spec-context (cdr entry)) desired
                  :key #'workspace-spec-context)
      (setf (workspace-group-workspaces group)
            (remove entry (workspace-group-workspaces group)))
      (river-workspace-v1-destroy (car entry))))
  (dolist (spec desired)
    (update-workspace (or (published-entry group (workspace-spec-context spec))
                          (create-workspace group spec))
                      spec)))

(defun create-workspace (group spec)
  "Create SPEC's workspace in GROUP, named and able to be activated. Return its
entry, recorded as sent with that name, no coordinate and the default state."
  (let ((entry (cons (make-instance 'river-workspace-v1)
                     (workspace-spec (workspace-spec-context spec)
                                     (workspace-spec-name spec) nil nil))))
    (setf (workspace-group-workspaces group)
          (append (workspace-group-workspaces group) (list entry)))
    (river-workspace-group-v1-create-workspace (workspace-group-proxy group) (car entry)
                                               nil (workspace-spec-name spec) :activate)
    entry))

(defun update-workspace (entry spec)
  "Send what of SPEC differs from the spec ENTRY last sent, and record SPEC as
sent."
  (destructuring-bind (proxy . sent) entry
    (setf (cdr entry) spec)
    (unless (string= (workspace-spec-name sent) (workspace-spec-name spec))
      (river-workspace-v1-set-name proxy (workspace-spec-name spec)))
    (unless (eql (workspace-spec-coordinate sent) (workspace-spec-coordinate spec))
      (river-workspace-v1-set-coordinates proxy (u32-array (workspace-spec-coordinate spec))))
    (unless (eq (workspace-spec-active-p sent) (workspace-spec-active-p spec))
      (river-workspace-v1-set-state proxy (if (workspace-spec-active-p spec) :active :default)))))

(defun activation-work (wm proxy)
  "Work for the WM thread when a bar asks to activate PROXY's workspace: switch
to its context, if WM still has it, as one unit (DEC-441). NIL when PROXY is no
published workspace."
  (let* ((group (wm-workspace-group wm))
         (entry (and group (find proxy (workspace-group-workspaces group) :key #'car))))
    (when entry
      (let ((context (workspace-spec-context (cdr entry))))
        (lambda ()
          (call-unit "a workspace activation"
                     (lambda ()
                       (when (find-context wm context)
                         (switch-to-context wm context)))
                     :actor :user))))))
