;;;; Which display an output is (SL-058): river's wl_output event, the name and
;;;; description that wl_output sends, and its release. No compositor: requests
;;;; are recorded, events are called as river would. PROXIED-OUTPUT is
;;;; t/layer-shell.lisp's.

(in-package #:orrery/tests)

(def-suite* output-identity :in :unit)

(defparameter *identity-requests*
  '((:manage-dirty . rwm:river-window-manager-v1-manage-dirty)
    (:output-release . wl:wl-output-release)
    (:destroy . wl:wayland-destroy)
    (:destroy-output . rwm:river-output-v1-destroy))
  "The requests identifying an output and losing it send, by the keyword
REQUESTS-SENT records them under.")

(defmacro with-bound-output ((wm output wl-output &key (version 4) bound) &body body)
  "Run BODY with WM, and OUTPUT, a sized output of it, after river named its
wl_output, global 42, which a stand-in binder answered with WL-OUTPUT at VERSION.
BOUND, when given, is the variable for what the binder was called with."
  (let ((calls (or bound (gensym "BOUND"))))
    `(let* ((,calls '())
            (,output (proxied-output 1000 800))
            (,wl-output (make-instance 'described-wl-output :version ,version))
            (,wm (make-test-wm :global-binder (lambda (name class)
                                                (push (list name class) ,calls)
                                                ,wl-output))))
       (declare (ignorable ,calls))
       (setf (wm-outputs ,wm) (list ,output))
       (let ((*wm* ,wm))
         (rwm:river-output-v1-wl-output (output-proxy ,output) 42))
       ,@body)))

(defun identity-sent (wm thunk)
  "The names of the *IDENTITY-REQUESTS* sent when river's events, THUNK, reach WM."
  (kinds (requests-sent *identity-requests*
                        (lambda () (let ((*wm* wm)) (funcall thunk))))))

(defun describe-output (wm wl-output connector description)
  "What is sent when river sends WL-OUTPUT's name, description and done."
  (identity-sent wm (lambda ()
                      (wl:wl-output-name wl-output connector)
                      (wl:wl-output-description wl-output description)
                      (wl:wl-output-done wl-output))))

(defun identity-facts (output)
  (let ((identity (output-identity output)))
    (and identity
         (list (display-identity-connector identity)
               (display-identity-description identity)))))

(test the-wl-output-river-names-is-bound
  (with-bound-output (wm output wl-output :bound bound)
    (is (equal '((42 described-wl-output)) bound))
    (is (eq wl-output (output-wl-output output)))))

(test an-output-is-identified-at-done-and-asks-for-a-manage-sequence
  (with-bound-output (wm output wl-output)
    (is (null (identity-sent wm (lambda ()
                                  (wl:wl-output-name wl-output "DP-1")
                                  (wl:wl-output-description wl-output "Dell (DP-1)")))))
    (is (null (output-identity output)) "identified before done")
    (is (equal '(:manage-dirty)
               (identity-sent wm (lambda () (wl:wl-output-done wl-output)))))
    (is (equal '("DP-1" "Dell (DP-1)") (identity-facts output)))))

(test only-a-new-or-changed-identity-asks-for-a-sequence
  (with-bound-output (wm output wl-output)
    (describe-output wm wl-output "DP-1" "Dell (DP-1)")
    ;; done ends geometry and mode changes too
    (is (null (identity-sent wm (lambda () (wl:wl-output-done wl-output)))))
    (is (equal '(:manage-dirty) (describe-output wm wl-output "DP-1" "LG (DP-1)")))
    (is (equal '("DP-1" "LG (DP-1)") (identity-facts output)))))

(test a-stopping-wm-records-an-identity-and-asks-for-nothing
  (with-bound-output (wm output wl-output)
    (setf (wm-stopping wm) :leaving)
    (is (null (describe-output wm wl-output "DP-1" "Dell (DP-1)")))
    (is (equal '("DP-1" "Dell (DP-1)") (identity-facts output)))))

(test a-removed-output-releases-its-wl-output
  "By wl_output.release where the version has it, else in the client alone."
  (loop for (version request) in '((4 :output-release) (2 :destroy))
        do (with-bound-output (wm output wl-output :version version)
             (is (equal (list request :destroy-output)
                        (identity-sent wm (lambda ()
                                            (rwm:river-output-v1-removed
                                             (output-proxy output))))))
             (is (null (describe-output wm wl-output "DP-1" "Dell (DP-1)"))
                 "a wl_output of no output asked for a sequence"))))

(test outputs-are-laid-out-once-identified-and-not-before
  (with-bound-output (wm output wl-output)
    (with-manage-config
      (with-test-root ((test-keymap))
        (let ((first-output (sized-output 800 600)))
          (setf (wm-outputs wm) (list first-output output)
                (output-x output) 800)
          (manage-sent wm)
          (is (null (monitor-area (focused-monitor wm))))
          (setf (output-identity first-output) (display-identity "DP-1" ""))
          (describe-output wm wl-output "DP-2" "Dell (DP-2)")
          (manage-sent wm)
          (is (equalp (rect 0 0 800 600) (monitor-area (monitor-on wm "DP-1"))))
          (is (equalp (rect 800 0 (output-width output) (output-height output))
                      (monitor-area (monitor-on wm "DP-2")))))))))
