;;;; Workspaces (IMP-062): contexts published to bars over river-workspace-v1.
;;;; No compositor: requests are recorded, and folded into what a bar shows.

(in-package #:orrery/tests)

(def-suite* workspaces :in :unit)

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

;;; Two displays, one holding its context

(test a-switch-from-the-bar-is-refused-when-every-display-holds
  "With the message of any other switch, and nothing changes."
  (let* ((wm (two-monitor-wm :workspace-manager :workspace-manager
                             :contexts '((:name "web") (:name "mail"))))
         (view (bar-view (workspaces-sent wm)))
         (mail (find "mail" view :key #'second :test #'equal)))
    (hold wm "web" "DP-1" "DP-2")
    (let ((before (context-state wm)))
      (is (equal '("orrery: All outputs held; nothing changed.")
                 (warnings-from (lambda () (request-activation wm (first mail))))))
      (is (equal before (context-state wm))))
    (hold wm nil "DP-2")
    (is (null (warnings-from (lambda () (request-activation wm (first mail))))))
    (is (eq (find-context wm "mail") (current-context wm)))))

(test the-message-names-the-held-context-when-the-focus-goes-to-its-display
  (let ((wm (two-monitor-wm :contexts '((:name "web")))))
    (hold wm "web" "DP-2")
    (flet ((said (connector)
             (let ((before (state-snapshot wm)))
               (focus-monitor (wm-seat wm) (monitor-on wm connector) wm)
               (context-change-message before (state-snapshot wm)))))
      (is (equal "web" (said "DP-2")))
      (is (equal "1" (said "DP-1")) "back on the shared one")
      (is (null (said "DP-1")) "the focus stays"))))
