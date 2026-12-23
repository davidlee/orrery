;;;; Workspaces fixtures (IMP-062): the requests a WM sends to publish its contexts
;;;; to bars, folded into what a bar shows, and a bar's activate request.

(in-package #:orrery/tests)

(defparameter *workspace-requests*
  '((:create-group . workspace:river-workspace-manager-v1-create-workspace-group)
    (:output-add . workspace:river-workspace-group-v1-output-add)
    (:create-workspace . workspace:river-workspace-group-v1-create-workspace)
    (:set-name . workspace:river-workspace-v1-set-name)
    (:set-coordinates . workspace:river-workspace-v1-set-coordinates)
    (:set-state . workspace:river-workspace-v1-set-state)
    (:destroy-workspace . workspace:river-workspace-v1-destroy))
  "The river requests RECONCILE-WORKSPACES sends, by the keyword REQUESTS-SENT
records them under.")

(defun workspaces-sent (wm &key signals)
  "The requests one RECONCILE-WORKSPACES of WM sends, oldest first, those
SIGNALS names failing (REQUESTS-SENT)."
  (requests-sent *workspace-requests* (lambda () (reconcile-workspaces wm))
                 :signals signals))

(defun u32-value (octets)
  "The uint32 a one-element Wayland array of OCTETS holds, little-endian."
  (loop for octet across octets
        for shift from 0 by 8
        sum (ash octet shift)))

(defun bar-view (requests &optional view)
  "What a bar shows after REQUESTS, applied to VIEW (by default nothing): one
\(PROXY NAME COORDINATE ACTIVE-P) per workspace, in creation order."
  (flet ((update (proxy function)
           (setf view (mapcar (lambda (entry)
                                (if (eq (first entry) proxy) (funcall function entry) entry))
                              view))))
    (dolist (request requests view)
      (destructuring-bind (kind &rest arguments) request
        (case kind
          (:create-workspace
           (destructuring-bind (group proxy identifier name capabilities) arguments
             (declare (ignore group identifier capabilities))
             (setf view (append view (list (list proxy name nil nil))))))
          (:set-name
           (update (first arguments)
                   (lambda (entry) (list* (first entry) (second arguments) (cddr entry)))))
          (:set-coordinates
           (update (first arguments)
                   (lambda (entry) (list (first entry) (second entry)
                                         (u32-value (second arguments)) (fourth entry)))))
          (:set-state
           (update (first arguments)
                   (lambda (entry) (list (first entry) (second entry) (third entry)
                                         (eq (second arguments) :active)))))
          (:destroy-workspace
           (setf view (remove (first arguments) view :key #'first))))))))

(defun shown (view)
  "VIEW without its proxies: (NAME COORDINATE ACTIVE-P) per workspace."
  (mapcar #'rest view))

(defun published-wm (&rest contexts)
  "A WM with the workspace manager bound and one output, whose further
contexts are CONTEXTS (as MAKE-TEST-WM takes them)."
  (let ((wm (make-test-wm :workspace-manager :workspace-manager :contexts contexts)))
    (setf (wm-outputs wm) (list (make-output :output)))
    wm))

;;; A bar's activate request: river sends activate_requested on the workspace,
;;; then a manage sequence, whose mailbox switches.

(defun request-activation (wm proxy)
  "Deliver activate_requested on PROXY to WM as river would, then run the work it
posted, as the next manage sequence would."
  (let ((*wm* wm))
    (workspace:river-workspace-v1-activate-requested proxy))
  (run-posted-work wm))
