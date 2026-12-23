;;;; Workspaces (IMP-062): contexts published to bars over river-workspace-v1.
;;;; No compositor: requests are recorded, and folded into what a bar shows.

(in-package #:orrery/tests)

(def-suite* workspaces :in :unit)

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

(test nothing-is-published-without-the-global
  (let ((wm (make-test-wm)))
    (setf (wm-outputs wm) (list (make-output :output)))
    (is (null (workspaces-sent wm)))))

(test failed-create-group-not-resent
  (let ((wm (published-wm)))
    (is (equal '(:create-group :error)
               (kinds (workspaces-sent wm :signals '(:create-group)))))
    (is (not (member :create-group (kinds (workspaces-sent wm)))))))

(test each-context-shows-in-sequence-by-name-or-position
  (let ((wm (published-wm '(:name "web"))))
    (is (equal '(("1" 1 t) ("web" 2 nil) ("3" 3 nil))
               (shown (bar-view (workspaces-sent wm))))
        "the trailing blank context shows too, by its position")))

(test one-group-holds-every-output-each-added-once
  (let* ((wm (published-wm))
         (first-sent (workspaces-sent wm)))
    (is (= 1 (count :create-group first-sent :key #'first)))
    (is (equal '(:output) (mapcar #'third (calls-named :output-add first-sent))))
    (push (make-output :second) (wm-outputs wm))
    (let ((second-sent (workspaces-sent wm)))
      (is (null (calls-named :create-group second-sent)))
      (is (equal '(:second) (mapcar #'third (calls-named :output-add second-sent)))))))

(test an-unchanged-sequence-sends-nothing
  (let ((wm (published-wm '(:name "web"))))
    (workspaces-sent wm)
    (is (null (workspaces-sent wm)))))

(test switching-moves-active-and-collects-the-blank-context
  (let* ((wm (published-wm '(:name "web")))
         (view (bar-view (workspaces-sent wm))))
    (switch-to-context wm (find-context wm "web"))
    (is (equal '(("web" 1 t) ("2" 2 nil))
               (shown (bar-view (workspaces-sent wm) view))))))

(test naming-a-context-renames-its-workspace
  (let* ((wm (published-wm))
         (view (bar-view (workspaces-sent wm))))
    (name-context wm (current-context wm) "mail")
    (is (equal '(("mail" 1 t) ("2" 2 nil))
               (shown (bar-view (workspaces-sent wm) view))))))

(test a-workspace-list-published-with-a-pin-has-no-entry-for-it
  (let* ((wm (make-pinned-wm :workspace-manager :workspace-manager
                             :contexts '((:name "web"))))
         (view (bar-view (workspaces-sent wm))))
    (is (= (length (context-sequence wm)) (length view))
        "the published list is not one workspace per sequence context")
    (is (equal '(("1" 1 t) ("web" 2 nil) ("3" 3 nil)) (shown view))
        "the pinned context was published")))

;;; A bar's activate request: river sends activate_requested on the workspace,
;;; then a manage sequence, whose mailbox switches.

(defun request-activation (wm proxy)
  "Deliver activate_requested on PROXY to WM as river would, then run the work it
posted, as the next manage sequence would."
  (let ((*wm* wm))
    (workspace:river-workspace-v1-activate-requested proxy))
  (run-posted-work wm))

(test activating-a-workspace-switches-to-its-context
  (let* ((wm (published-wm '(:name "web")))
         (web (find "web" (bar-view (workspaces-sent wm)) :key #'second :test #'equal)))
    (request-activation wm (first web))
    (is (eq (find-context wm "web") (current-context wm)))))

(test a-failed-activation-leaves-the-current-context
  ;; the switch is one unit: a failure after the context became current puts it back
  (let* ((wm (published-wm '(:name "web")))
         (web (find "web" (bar-view (workspaces-sent wm)) :key #'second :test #'equal))
         (current (current-context wm))
         (texts '()))
    (is-fault-sound
     (with-fault ('orrery.wm::tidy-contexts :at :before
                                            :witness (lambda () (current-context wm)))
       (setf texts (reported-text (lambda () (request-activation wm (first web)))))))
    (is (= 1 (length texts)) "expected one report, got ~S" texts)
    (is (eq current (current-context wm)) "the failed switch left another context current")))

(test activating-an-unknown-workspace-changes-nothing
  (let* ((wm (published-wm '(:name "web")))
         (current (current-context wm)))
    (workspaces-sent wm)
    (request-activation wm (make-instance 'workspace:river-workspace-v1))
    (is (eq current (current-context wm)))))
