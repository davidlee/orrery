(in-package #:orrery/tests)

;;; REQ-017 against a real foot terminal (SL-030 PHASE-05, EX-7): a pad
;;; defined in a fixture config home, whose init file calls define-pad, toggled
;;; through the commands while orrery runs against a headless river. The WM
;;; thread sees only global values, so the test saves *PADS*, sets it empty,
;;; and loads the config home's init file.

(def-suite* pads-headless :in :integration)

(defparameter *pads-config-home*
  (asdf:system-relative-pathname "orrery" "t/fixtures/config-homes/pads/")
  "The fixture config home whose orrery/init.lisp defines the test's pad.")

(defun pad-window (name app-id)
  "The attachable window floating in the pad NAME of the running WM whose app id
is APP-ID, read on the WM thread, or NIL while it has not arrived."
  (in-wm (let ((pad (find-context *wm* name)))
           (and pad
                (find-if (lambda (window)
                           (and (equal app-id (window-app-id window))
                                (attachable-p *wm* window)
                                (floating-in-p pad window)))
                         (wm-windows *wm*))))))

(defun pad-drawn-p (name window)
  "True when a fresh plan of the pad NAME's cell places WINDOW visibly. Read on
the WM thread."
  (in-wm (let* ((pad (find-context *wm* name))
                (placement (and pad
                                (plan-placement
                                 (fresh-plan *wm* (context-cell pad)) window))))
           (and placement (placement-visible-p placement) t))))

(defun windows-with-app-id (app-id)
  "How many windows the running WM manages with APP-ID. Read on the WM thread."
  (in-wm (count app-id (wm-windows *wm*)
                :key #'window-app-id :test #'equal)))

(defun rendered-request-p (request proxy start)
  "True when a completed render bracket among the requests observed since START,
an index into the observed request record, sends REQUEST on PROXY."
  (some (lambda (bracket)
          (member proxy (requested-proxies request bracket)))
        (render-brackets (nthcdr start (observed-requests)))))

(defun live-pad-dim-surface ()
  "The live chrome surface of the running WM whose item is keyed (:pad-dim),
read on the WM thread, or NIL."
  (in-wm (find '(:pad-dim)
               (orrery.wm::live-chrome-surfaces *wm*)
               :key (lambda (surface)
                      (chrome-item-key (chrome-surface-item surface)))
               :test #'equal)))

(test toggle-show-pad-launches-hides-and-shows-a-real-terminal
  ;; REQ-017's three criteria: toggling an absent pad launches its command and
  ;; shows the window that arrives; toggling again hides it without closing it;
  ;; and it is shown in whichever context is current.
  (with-saved-values (*pads*)
    (setf *pads* '())
    (with-session (nil (test-style :pad-dim #x11223344))
      (load-init-file (merge-pathnames "orrery/init.lisp" *pads-config-home*))
      (is (= 1 (length *pads*)) "the fixture init file defined no pad: ~S" *pads*)
      (with-observer
        (with-request-observer (rwm:river-window-v1 rwm:river-node-v1
                                com.andrewsoutar.cl-wayland-client:wl-surface)
          (spawn-windows 1)
          (let ((tree (in-wm (proxy-form *wm*)))
                (pad "scratch")
                (app-id "orrery-test-pad")
                (box '(1/4 1/4 1/2 1/2)))
            ;; (1) absent: the toggle spawns the command and shows the window.
            (let ((start (length (observed-requests))))
              (in-wm (toggle-show-pad pad))
              (let ((window (wait-for (lambda () (pad-window pad app-id)))))
                (is (not (null window)) "the pad's window never arrived")
                (let ((proxy (in-wm (window-proxy window))))
                  (is-true (wait-for (lambda ()
                                       (rendered-request-p
                                        'rwm:river-window-v1-show proxy start)))
                           "the launching render did not show the pad's window")
                  (is (= 1 (windows-with-app-id app-id))
                      "the WM manages ~D windows of the pad" (windows-with-app-id app-id))
                  (is (eq window (in-wm (orrery.commands::focused-window)))
                      "the arrival is not the seat's keyboard focus")
                  (is (equal box (in-wm (floating-box-form (find-context *wm* pad) window)))
                      "the arrival did not take the definition's box")
                  (is (equal tree (in-wm (proxy-form *wm*)))
                      "the launch changed the workspace's tree")
                  (let* ((chrome (wait-for #'live-pad-dim-surface))
                         (surface (and chrome (chrome-surface-surface chrome))))
                    (is-true chrome "the pad dim has no live chrome surface after the show")
                    (is-true surface "the pad dim's chrome surface has no wl_surface")
                    (is-true (wait-for
                              (lambda ()
                                (rendered-request-p
                                 'com.andrewsoutar.cl-wayland-client:wl-surface-attach
                                 surface start)))
                             "the showing render did not attach the pad dim's surface"))
                  ;; (2) shown: the toggle hides it, closing nothing.
                  (let ((start (length (observed-requests))))
                    (in-wm (toggle-show-pad pad))
                    (is-true (wait-for (lambda ()
                                         (rendered-request-p
                                          'rwm:river-window-v1-hide proxy start)))
                             "the hiding render did not hide the pad's window"))
                  (is-true (wait-for (lambda () (null (live-pad-dim-surface))))
                           "the pad dim stayed live after the hide")
                  (is (null (in-wm (shown-pad))) "the second toggle did not hide the pad")
                  (is (member window (in-wm (wm-windows *wm*)))
                      "hiding the pad closed its window")
                  (is (in-wm (attachable-p *wm* window))
                      "hiding the pad made its window unattachable")
                  ;; (3) in whichever context is current: switch, then show it again.
                  (let ((before (in-wm (current-context))))
                    (in-wm (switch-context "elsewhere"))
                    (is (not (eq before (in-wm (current-context))))
                        "fixture: the switch left the context the pad was launched over"))
                  (let ((start (length (observed-requests))))
                    (in-wm (toggle-show-pad pad))
                    (is-true (wait-for (lambda ()
                                         (rendered-request-p
                                          'rwm:river-window-v1-show proxy start)))
                             "the re-showing render did not show the pad's window"))
                  (is (eq (in-wm (find-context *wm* pad)) (in-wm (shown-pad)))
                      "the third toggle did not show the pad in the current context")
                  (is (eq window (pad-window pad app-id))
                      "the pad holds another window than the one it had")
                  (is (= 1 (windows-with-app-id app-id))
                      "the WM manages ~D windows of the pad" (windows-with-app-id app-id))
                  (is-true (wait-for (lambda () (pad-drawn-p pad window)))
                           "the shown pad's window is not drawn"))))))))))

(test a-window-in-a-hidden-pad-starts-and-closes
  ;; ISS-048: river starts a client once a size is proposed for it, and only
  ;; river can show that 0 x 0 does. The pad is hidden before its window arrives.
  (with-saved-values (*pads*)
    (setf *pads* '())
    (with-session (nil (test-style))
      (load-init-file (merge-pathnames "orrery/init.lisp" *pads-config-home*))
      (let ((pad "scratch")
            (app-id "orrery-test-pad"))
        (in-wm (toggle-show-pad pad) (toggle-show-pad pad))
        (flet ((hidden-p () (null (in-wm (shown-pad)))))
          (is-true (hidden-p) "fixture: the pad is shown")
          (let ((window (wait-for (lambda () (pad-window pad app-id)))))
            (is (not (null window)) "the pad's window never arrived")
            (when window
              (is-true (wait-for (lambda () (in-wm (and (plusp (window-width window))
                                                        (plusp (window-height window))))))
                       "the window reported no dimensions")
              (is-true (hidden-p) "the pad was shown meanwhile")
              (is (eq window (pad-window pad app-id)) "the window left the pad")
              (in-wm (request-close window))
              (is-true (wait-for (lambda () (in-wm (not (member window (wm-windows *wm*))))))
                       "the window did not close")
              (is-true (hidden-p) "the pad was shown to close it"))))))))
