(in-package #:orrery/tests)

;;; START-RESTORED and RELEASE-RESTORE-HOLD against a headless river (SL-017
;;; design § Restore): the composition main makes, driven with a state path of
;;; the test's own. The restore's content has its own tests; these show that
;;; the pieces are connected.

(def-suite* restart-headless :in :integration)

(defun saver-thread-count ()
  "How many saver threads are alive."
  (count "orrery saver" (sb-thread:list-all-threads)
         :key #'sb-thread:thread-name :test #'equal))

(defun call-with-wm-blocked (function)
  "Call FUNCTION with the WM thread blocked inside a call-in-wm, until FUNCTION
returns. The blocker is always released and joined, so a failure cannot hang the
run."
  (let* ((entered (sb-thread:make-semaphore :name "test blocker entered"))
         (proceed (sb-thread:make-semaphore :name "test blocker proceed"))
         (blocker (sb-thread:make-thread
                   (lambda ()
                     (ignore-errors
                      (in-wm (sb-thread:signal-semaphore entered)
                             (sb-thread:wait-on-semaphore proceed :timeout 10))))
                   :name "test blocker")))
    (unwind-protect
         (progn (await-semaphore entered)
                (funcall function))
      (sb-thread:signal-semaphore proceed)
      (sb-thread:join-thread blocker :timeout 10 :default nil))))

(test start-seeds-the-minter-with-the-saved-ids
  "A smoke test of the wiring: the generator is random, so this cannot prove the
seeding; PHASE-07's seeded minter test does."
  (let ((saved-ids (saved-state-ids (saved-state-of))))
    (is-true saved-ids)
    (with-headless-river (display)
      (with-saved-values (*style*)
        (setf *style* (make-style))
        (start :display display :restore (saved-state-of) :hold t)
        (unwind-protect
             (let ((minted (in-wm (loop repeat 100 collect (funcall (wm-minter *wm*))))))
               (is (= 100 (length minted)))
               (is-false (intersection minted saved-ids :test #'string=)))
          (stop))))))

(test start-restored-without-a-path-holds-and-saves-nothing
  (with-headless-river (display)
    (with-restored-orrery ((wm saver) display nil)
      (is-true wm)
      (is-true (wm-held-p wm))
      (is-false saver))))

(test a-wm-that-fails-to-start-stops-the-saver
  (with-headless-river (display)
    (with-orrery (display)
      (with-state-path (path)
        (let ((before (saver-thread-count)))
          (signals error (start-restored path *saved-session* :display display))
          (is (= before (saver-thread-count)))
          (is-false (probe-file path)))))))

(test start-restored-gives-the-wm-what-it-read
  (with-headless-river (display)
    (with-state-path (path)
      (put-text path (restart-file-text
                      (body-literal :contexts (list (context-literal :name "work")))))
      (with-restored-orrery ((wm saver) display path)
        (release-restore-hold wm)
        (is-eventually (member "work" (in-wm (context-names wm)) :test #'equal)
                       "the WM never held the saved context")))))

(test start-restored-subscribes-the-saver-to-the-wm
  (with-headless-river (display)
    (with-state-path (path)
      (with-restored-orrery ((wm saver) display path)
        (is-false (probe-file path))
        (release-restore-hold wm)
        (in-wm (name-context wm (current-context wm) "renamed"))
        (is-eventually (member "renamed" (file-context-names path) :test #'equal)
                       "the renamed context never reached the file")))))

(test release-restore-hold-posts-exactly-one-item
  (with-headless-river (display)
    (with-restored-orrery ((wm saver) display nil)
      (multiple-value-bind (queued-before queued-after)
          (call-with-wm-blocked
           (lambda ()
             (let ((queued (length (queued-items (wm-mailbox wm)))))
               (release-restore-hold wm)
               (values queued (length (queued-items (wm-mailbox wm)))))))
        (is (= (1+ queued-before) queued-after))
        (is-eventually (not (wm-held-p wm)) "the hold was never released")))))

(test release-restore-hold-requests-a-sequence-of-an-idle-wm
  "Nothing else drives the WM once it is quiet: only the release's own request
runs the sequence that drains it."
  (with-headless-river (display)
    (with-observer
      (with-restored-orrery ((wm saver) display nil)
        (is-true (await-manage-quiet 0) "the WM never went quiet")
        (let ((sequences (observed-manage-count)))
          (is-true (wm-held-p wm))
          (release-restore-hold wm)
          (is-eventually (not (wm-held-p wm)) "the hold was never released")
          (is (< sequences (observed-manage-count))))))))

(test release-restore-hold-does-nothing-once-the-wm-has-stopped
  (with-headless-river (display)
    (with-restored-orrery ((wm saver) display nil)
      (stop)
      (is-false (gate-open-p (wm-gate wm)))
      (let ((queued (length (queued-items (wm-mailbox wm)))))
        (finishes (release-restore-hold wm))
        (is (= queued (length (queued-items (wm-mailbox wm)))))
        (is-true (wm-held-p wm))))))
