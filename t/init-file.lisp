(in-package #:orrery/tests)

;;;; The session's init file: loaded if present; a failure in it is reported,
;;;; not fatal, so a broken init file still leaves a usable session.

(def-suite* init-file :in :unit)

(defvar *init-file-mark* nil
  "Set by the init files these tests write.")

(defun call-with-init-file (text function)
  "Call FUNCTION with the pathname of a temporary file holding TEXT."
  (uiop:with-temporary-file (:pathname path :stream stream :direction :output
                             :type "lisp")
    (write-string text stream)
    :close-stream
    (funcall function path)))

(defun load-init-file-reporting (path)
  "Load PATH as the session does; return what it reported on *ERROR-OUTPUT*."
  (with-output-to-string (*error-output*)
    (load-init-file path)))

(test init-file-is-loaded
  (setf *init-file-mark* nil)
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
                       #'load-init-file-reporting)
  (is (eq :loaded *init-file-mark*)))

(test init-file-failure-is-reported-not-signalled
  (setf *init-file-mark* nil)
  (let ((report (call-with-init-file
                 "(setf orrery/tests::*init-file-mark* :before)
                  (error \"a broken init file\")
                  (setf orrery/tests::*init-file-mark* :after)"
                 #'load-init-file-reporting)))
    (is (eq :before *init-file-mark*) "the forms before the error did not run")
    (is (search "a broken init file" report)
        "the report does not name the error: ~S" report)))

(test init-file-failure-is-reported-once-to-the-sink
  (let ((reports (nth-value 1 (contained-reports
                               (lambda ()
                                 (call-with-init-file "(error \"a broken init file\")"
                                                      #'load-init-file-reporting))))))
    (is (= 1 (length reports)) "reports: ~S" reports)
    (is (eq :contained (first (first reports))))
    (is (eq 'simple-error (third (first reports))))))

(test missing-init-file-is-ignored
  (is (string= "" (load-init-file-reporting #p"/nonexistent/orrery/init.lisp"))))

;;; The load's time and the sequence that carries it

(defun load-recorded (wm path)
  "Load PATH as the session does with *WM* bound to WM, its send recorded by
RECORDED-SEND; return the keywords recorded, oldest first."
  (let ((*wm* wm))
    (recorded-send wm (lambda () (load-init-file path)))))

(defun is-posted-by-load (description wm path)
  "Load PATH in WM and check that it posts one item and asks river for the
sequence that runs it."
  (let ((sent (load-recorded wm path))
        (posted (length (queued-items (wm-mailbox wm)))))
    (is (= 1 posted) "~A: the load posted ~D items" description posted)
    (is (equal '(:manage-dirty :flush) sent)
        "~A: the load sent ~S" description sent)))

(test a-complete-load-sets-its-time
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
    (lambda (path)
      (with-clock (clock-instant now 1000)
        (with-saved-wm (wm a b calls)
          (loop for (which loaded) in '(("first" 2000) ("second" 4000))
                do (setf now loaded)
                   (is-posted-by-load which wm path)
                   ;; the sequence runs later than the load
                   (setf now (+ loaded 1000))
                   (manage-recorded wm)
                   (is (equal (run-literal :started 1000 :restored nil
                                           :config-loaded loaded)
                              (snapshot-run (last-published calls)))
                       "the ~A load's run fact is ~S" which
                       (snapshot-run (last-published calls)))))))))

(test a-failing-load-sets-no-time
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
    (lambda (good)
      (call-with-init-file "(setf orrery/tests::*init-file-mark* :before)
                             (error \"a broken init file\")
                             (setf orrery/tests::*init-file-mark* :after)"
        (lambda (bad)
          (with-clock (clock-instant now 1000)
            (with-saved-wm (wm a b calls)
              (setf now 2000)
              (load-recorded wm good)
              (setf now 3000)
              (manage-recorded wm)
              (is (equal (run-literal :started 1000 :restored nil
                                       :config-loaded 2000)
                         (snapshot-run (last-published calls)))
                  "fixture: the good load did not set the time")
              (setf *init-file-mark* nil
                    now 4000)
              (let* ((sent nil)
                     (fault nil)
                     (report (with-output-to-string (*error-output*)
                              (setf fault
                                    (escaped (lambda ()
                                               (setf sent (load-recorded wm bad))))))))
                (is (eq :before *init-file-mark*)
                    "the failing file did not run its first form")
                (is (null fault) "the failing load signalled ~S" fault)
                (is (search "a broken init file" report)
                    "the failing load did not report the error: ~S" report)
                (is (null sent) "the failing load sent ~S" sent)
                (is (null (queued-items (wm-mailbox wm)))
                    "the failing load posted ~S" (queued-items (wm-mailbox wm))))
              (setf now 5000)
              (manage-recorded wm)
              (is (equal (run-literal :started 1000 :restored nil
                                       :config-loaded 2000)
                         (snapshot-run (last-published calls)))
                  "the failing load changed the time to ~S"
                  (snapshot-run (last-published calls))))))))))

(test no-wm-or-no-file-posts-nothing
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
    (lambda (path)
      (flet ((no-signal-or-report (what function)
               (let* ((fault nil)
                      (sent nil)
                      (report (with-output-to-string (*error-output*)
                               (setf fault
                                     (escaped (lambda ()
                                                (setf sent (funcall function))))))))
                 (is (null fault) "~A signalled ~S" what fault)
                 (is (string= "" report) "~A reported ~S" what report)
                 sent)))
        (setf *init-file-mark* nil)
        (let ((sent (no-signal-or-report
                     "loading with no WM"
                     (lambda () (load-recorded nil path)))))
          (is (eq :loaded *init-file-mark*) "the file was not loaded without a WM")
          (is (null sent) "loading with no WM sent ~S" sent))
        (with-saved-wm (wm a b calls)
          (let ((sent (no-signal-or-report
                       "loading a missing file"
                       (lambda ()
                         (load-recorded wm #p"/nonexistent/orrery/init.lisp")))))
            (is (null sent) "loading a missing file sent ~S" sent)
            (is (null (queued-items (wm-mailbox wm)))
                "loading a missing file posted")
            (is (null (wm-config-loaded wm))
                "loading a missing file set a time"))
          (close-gate (wm-gate wm))
          (setf *init-file-mark* nil)
          (let ((sent (no-signal-or-report
                       "loading with the gate closed"
                       (lambda () (load-recorded wm path)))))
            (is (eq :loaded *init-file-mark*)
                "the file was not loaded with the gate closed")
            (is (null sent) "loading with the gate closed sent ~S" sent)
            (is (null (queued-items (wm-mailbox wm)))
                "loading with the gate closed posted")
            (is (null (wm-config-loaded wm))
                "loading with the gate closed set a time")))))))

(test the-first-publish-has-the-startup-load
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
    (lambda (path)
      (loop for pre-manage in '(nil t)
            do (with-clock (clock-instant now 1000)
                 (with-saved-wm (wm a b calls :held-p t)
                   (let ((how (if pre-manage "with a manage" "without a manage")))
                     (setf now 2000)
                     (is-posted-by-load how wm path)
                     (when pre-manage
                       (setf now 2500)
                       (manage-recorded wm))
                     (is (zerop (call-count calls))
                         "~A: a publish happened before the release" how)
                     (setf now 3000)
                     (recorded-send wm (lambda () (release-restore-hold wm)))
                     (setf now 4000)
                     (manage-recorded wm)
                     (is (= 1 (call-count calls))
                         "~A: the release published ~D times" how
                         (call-count calls))
                     (let ((first-call (first (funcall calls))))
                       (when first-call
                         (destructuring-bind (old new) first-call
                           (is (null old)
                               "~A: the first publish's old snapshot is not NIL" how)
                           (is (equal (run-literal :started 1000 :restored nil
                                                    :config-loaded 2000)
                                      (snapshot-run new))
                               "~A: the first snapshot's run fact is ~S" how
                               (snapshot-run new))))))))))))

(test an-init-files-default-rule-reaches-the-first-context
  (call-with-init-file "(setf orrery:*default-rule* 'orrery:run-h)"
    (lambda (path)
      (with-restore (wm () calls :held-p t) nil
        (load-recorded wm path)
        (recorded-send wm (lambda () (release-restore-hold wm)))
        (manage-recorded wm)
        (is (eq 'run-h (container-rule (cell-tree (presented-cell wm)))))))))

;;; The init file shipped for users to copy

(defun uncomment-forms (text)
  "TEXT with each line that starts \"; \" uncommented: the starter file's
commented forms. Its prose starts \";;\" or more."
  (format nil "~{~A~%~}"
          (mapcar (lambda (line)
                    (if (uiop:string-prefix-p "; " line) (subseq line 2) line))
                  (uiop:split-string text :separator '(#\Newline)))))

(defun cl-user-symbols ()
  (loop for symbol being the present-symbols of :cl-user collect symbol))

(test the-starter-file-changes-nothing-until-it-is-edited
  (let ((starter (asdf:system-relative-pathname
                  "orrery" "packaging/examples/init.lisp"))
        (symbols (cl-user-symbols)))
    (unwind-protect
         (with-fresh-command-table
           (with-saved-values (*root-keymap* orrery:*terminal* *style*)
             (let ((keymap (test-keymap "Super+Ctrl+Shift+F12" 'quit
                                        "Super+f" 'foo
                                        "Super+Shift+g" 'bar))
                   (terminal 'foo)
                   (style (test-style)))
               (setf *root-keymap* keymap
                     orrery:*terminal* terminal
                     *style* style)
               (let ((report (load-init-file-reporting starter)))
                 (is (string= "" report) "as it stands it reports ~S" report))
               (is (eq keymap *root-keymap*) "as it stands it changes the keys")
               (is (eq terminal orrery:*terminal*)
                   "as it stands it changes the terminal")
               (is (eq style *style*) "as it stands it changes the style")
               (let* ((text (uiop:read-file-string starter :external-format :utf-8))
                      (edited (uncomment-forms text)))
                 (is (string/= text edited) "no form was uncommented")
                 (let ((report (call-with-init-file edited
                                                    #'load-init-file-reporting)))
                   (is (string= "" report) "uncommented it reports ~S" report))
                 (is (not (eq keymap *root-keymap*)) "no key form took effect")
                 (is (not (eq terminal orrery:*terminal*))
                     "no terminal form took effect")
                 (is (not (eq style *style*)) "no style form took effect")))))
      (dolist (symbol (set-difference (cl-user-symbols) symbols))
        (fmakunbound symbol)
        (unintern symbol :cl-user)))))

;;; The two lines that whoever runs the session acts on (RSK-016)

(defun socket-pair ()
  "Two connected descriptors that keep each write apart: a read returns one."
  (let ((descriptors (make-array 2 :element-type '(signed-byte 32)))
        (unix 1) (seqpacket 5))
    (sb-sys:with-pinned-objects (descriptors)
      (assert (zerop (sb-alien:alien-funcall
                      (sb-alien:extern-alien
                       "socketpair" (function sb-alien:int sb-alien:int sb-alien:int
                                              sb-alien:int sb-sys:system-area-pointer))
                      unix seqpacket 0 (sb-sys:vector-sap descriptors)))))
    (values (aref descriptors 0) (aref descriptors 1))))

(defun next-write (descriptor)
  "The text of the next write to DESCRIPTOR's peer, or NIL once that is closed."
  (let* ((octets (make-array 4096 :element-type '(unsigned-byte 8)))
         (count (sb-sys:with-pinned-objects (octets)
                  (sb-posix:read descriptor (sb-sys:vector-sap octets)
                                 (length octets)))))
    (when (plusp count)
      (sb-ext:octets-to-string octets :end count :external-format :utf-8))))

(defun writes-of (function)
  "Call FUNCTION with a descriptor; return the text of each write it made there."
  (multiple-value-bind (read write) (socket-pair)
    (unwind-protect
         (progn (unwind-protect (funcall function write)
                  (sb-posix:close write))
                (loop for text = (next-write read)
                      while text collect text))
      (sb-posix:close read))))

(defun startup-writes (wm)
  "What ANNOUNCE-STARTUP-COMPLETE writes for WM."
  (writes-of (lambda (descriptor)
               (orrery.session::announce-startup-complete wm descriptor))))

(test each-line-a-watcher-acts-on-is-written-whole
  "One write, with a newline at each end, so that no other thread's text, a line
cut short included, can share its line."
  (is (equal (list (format nil "~%orrery: managing wayland-é~%"))
             (writes-of
              (lambda (descriptor)
                (funcall (orrery.session::announce-managing descriptor)
                         (reinitialize-instance (make-test-wm)
                                                :display-name "wayland-é"))))))
  (is (equal (list (format nil "~%orrery: startup-complete~%"))
             (startup-writes (make-test-wm)))))

(test startup-is-announced-only-while-orrery-runs-with-no-stop-pending
  (let ((stopping (make-test-wm))
        (finished (make-test-wm)))
    (setf (orrery.wm::wm-stopping stopping) :requested
          (wm-finished-p finished) t)
    (is (null (startup-writes stopping)))
    (is (null (startup-writes finished)))))
