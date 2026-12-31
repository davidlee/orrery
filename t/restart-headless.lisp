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
seeding; A-RESTORED-MINTER-NEVER-RETURNS-A-SAVED-ID proves RESTORED-MINTER, which
START calls."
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
  "Nothing else drives the WM once it is idle: only the release's own request
runs the sequence that drains it."
  (with-headless-river (display)
    (with-observer
      (with-restored-orrery ((wm saver) display nil)
        (is-true (await-idle-after 0) "the WM never went idle")
        (let ((sequences (observed-manage-count)))
          (is-true (wm-held-p wm))
          (release-restore-hold wm)
          (is-eventually (not (wm-held-p wm)) "the hold was never released")
          ;; The hold goes inside the sequence; the count rises when it ends.
          (is-eventually (< sequences (observed-manage-count))
                         "no manage sequence finished after the release"))))))

(test release-restore-hold-does-nothing-once-the-wm-has-stopped
  (with-headless-river (display)
    (with-restored-orrery ((wm saver) display nil)
      (stop)
      (is-false (gate-open-p (wm-gate wm)))
      (let ((queued (length (queued-items (wm-mailbox wm)))))
        (finishes (release-restore-hold wm))
        (is (= queued (length (queued-items (wm-mailbox wm)))))
        (is-true (wm-held-p wm))))))

;;; A real restart (PHASE-11): the whole path under a headless river, with
;;; the state path, the session and the shipped defaults the tests' own.

(defun recorded-arrangement (wm)
  "What a restart must preserve, read from WM: its state as a saved state (a
snapshot passed through the codec), its context names in order, and its
KEYBOARD-PLACE."
  (in-wm (list (snapshot-state-form (state-snapshot wm))
               (context-names wm)
               (keyboard-place (current-seat) wm))))

(defun arrange-windows ()
  "Make an arrangement every part of the restart state shows: six windows in
the context \"mail\", the second moved to \"code\", the root's rule and a param
set to non-default values, the third window floating, the last two floating as one
container, the sixth minimised, an embed of \"code\", and the oldest focused. Leaves \"mail\" current."
  (spawn-windows 6)
  (in-wm
    (let* ((mail (current-context))
           (windows (tree-windows (cell-tree (cell-of *wm* mail)))))
      (name-context *wm* mail "mail")
      (switch-context "code")
      (let ((code (current-context)))
        (switch-to-context *wm* mail)
        (move-window-to-cell *wm* (current-seat) (second windows)
                             (cell-of *wm* code) (cell-of *wm* mail))
        (attach-embed *wm* (current-seat) (cell-to-embed *wm* code)
                      (context-cell mail (focused-monitor))))
      (set-rule 'share-v :root)
      (edit-tree (presented-cell)
                 (lambda (tree) (tree-set-param tree :root :ratio 2/3)))
      (focus-window (sixth windows))
      (minimise)
      (focus-window (third windows))
      (toggle-floating)
      (focus-window (fifth windows))
      (group-up)
      (select-parent)
      (toggle-floating)
      (focus-window (first windows)))))

(defun put-octets (path octets)
  "Make PATH hold OCTETS."
  (with-open-file (stream path :direction :output :if-exists :supersede
                               :element-type '(unsigned-byte 8))
    (write-sequence octets stream)))

(test the-arrangement-survives-a-restart
  ;; the arrangement has a shown pad with the keyboard. river keeps its keyboard
  ;; focus while no orrery runs, so a workspace window takes the keyboard before
  ;; the stop, and the file saved before that is put back: the pad's window gets
  ;; the last key only if the restored orrery asked river for it.
  (with-saved-values (*default-rule* *new-window-policy*)
    (setf *default-rule* 'master-stack
          *new-window-policy* :after-focused)
    (with-session-directory
      (with-headless-river (display)
        (with-state-path (path)
          (with-observer
            (let (recorded saved-octets pad-file)
              (with-restored-orrery ((wm saver) display path)
                (release-restore-hold wm)
                (is-eventually (not (wm-held-p wm)) "the hold was never released")
                (arrange-windows)
                (is (equal '(1 2) (in-wm (mapcar (lambda (entry)
                                                   (length (item-windows (child-item entry))))
                                                 (cell-floating (presented-cell)))))
                    "fixture: a window and a container of two do not float")
                (multiple-value-bind (base-file base-window) (spawn-recording-window)
                  (multiple-value-bind (file pad-window) (spawn-recording-window)
                    (setf pad-file file)
                    (in-wm (focus-window pad-window)
                           (send-to-pad "term")
                           (show-pad "term"))
                    (is-true (await-idle-after 0) "the WM never went idle")
                    (setf recorded (recorded-arrangement wm))
                    (is (equal (in-wm (list (window-identifier pad-window)
                                            (context-id (find-context *wm* "term"))))
                               (third recorded))
                        "the pad's window does not have the keyboard: ~S"
                        (third recorded)))
                  (is-true (wait-for (lambda ()
                                       (equal (first recorded) (file-state-form path))))
                           "the file never came to hold the arrangement")
                  (setf saved-octets (file-octets path))
                  (in-wm (focus-window base-window))
                  (is-eventually (equal (window-identifier base-window)
                                        (first (in-wm (keyboard-place (current-seat) *wm*))))
                                 "the workspace window never took the keyboard")
                  (type-line display "a")
                  (await-text base-file "a")))
              (put-octets path saved-octets)
              (with-restored-orrery ((wm saver) display path)
                (release-restore-hold wm)
                (wait-for (lambda ()
                            (and (not (wm-held-p wm))
                                 (equal recorded (recorded-arrangement wm)))))
                (is-true (in-wm (every #'window-identifier (wm-windows *wm*)))
                         "river did not announce identifiers before the first manage sequence")
                (is (notany #'zerop (in-wm (mapcar #'window-width (wm-windows *wm*))))
                    "a window has no size after the restart")
                (let ((restored (recorded-arrangement wm)))
                  (is (equal recorded restored)
                      "the restored arrangement differs.~%before: ~S~%after: ~S"
                      recorded restored))
                (type-line display "b")
                (await-text pad-file "b")))))))))

(defun river-session (runtime display)
  "The session identity restart-store reads from the river on DISPLAY, a socket
in the directory RUNTIME."
  (nth-value 1 (restart-store
                :xdg-runtime-dir (string-right-trim "/" (uiop:native-namestring runtime))
                :wayland-display (file-namestring display)
                :wayland-socket nil)))

(test a-file-from-another-river-is-refused
  (with-runtime-directory (runtime)
    (with-state-path (path)
      (let (name-a session-a)
        (with-headless-river (display :xdg-runtime-dir runtime)
          (setf name-a (file-namestring display)
                session-a (river-session runtime display))
          (is-true session-a "river A gave no session identity")
          (with-restored-orrery ((wm saver) display path :session session-a)
            (release-restore-hold wm)
            (in-wm (name-context *wm* (current-context) "from-river-a"))
            (is-true (wait-for (lambda ()
                                 (member "from-river-a" (file-context-names path)
                                         :test #'equal)))
                     "the file never named the context")))
        (with-headless-river (display :xdg-runtime-dir runtime)
          (let ((session-b (river-session runtime display))
                (set-aside-calls 0))
            (is (equal name-a (file-namestring display))
                "river B did not reuse river A's display name")
            (is-true session-b "river B gave no session identity")
            (is (not (equal session-a session-b))
                "the two rivers have one session identity, ~S" session-a)
            (let ((saved (read-restart-state path session-a
                                             (lambda () (incf set-aside-calls)))))
              (is-true saved "the file is not valid for river A's identity")
              (is (member "from-river-a" (getf (saved-state-form saved) :contexts)
                          :key (lambda (context) (getf context :name)) :test #'equal))
              (is (zerop set-aside-calls)))
            (let* ((*saver-reports* (make-instance 'report-recorder))
                   (*error-output* *saver-reports*))
              (with-restored-orrery ((wm saver) display path :session session-b)
                (release-restore-hold wm)
                (is-eventually (not (wm-held-p wm)) "the hold was never released")
                (is (plusp (reported-count "another river session"))
                    "no report of another river session: ~S" (reported-lines))
                (is-false (member "from-river-a" (in-wm (context-names wm))
                                  :test #'equal)
                          "the second river's WM restored the first one's context")))))))))

(test the-feed-names-one-river-session-across-a-restart
  (with-session-directory
    (with-runtime-directory (runtime)
      (with-headless-river (display :xdg-runtime-dir runtime)
        (with-state-path (path)
          (with-observer
            (let ((session (river-session runtime display))
                  (listener nil))
              (labels ((window-ids (snapshot)
                         (map 'list (lambda (window) (fact window "id"))
                              (fact snapshot "windows")))
                       (seen (server)
                         ;; what a new subscriber can hold on to
                         (with-event-stream (stream server)
                           (let ((snapshot (next-event stream)))
                             (list (fact snapshot "river_session")
                                   (window-ids snapshot))))))
                (let (before)
                  (with-restored-orrery ((wm saver) display path :session session)
                    (release-restore-hold wm)
                    (spawn-windows 1)
                    (is-true (await-idle-after 0) "the WM never went idle")
                    (with-control-socket (server)
                      (setf before (seen server))
                      (is (equal before (seen server))
                          "two subscribers were told different things")))
                  (is (stringp (first before)) "no river session: ~S" before)
                  (is (= 1 (length (second before))))
                  (with-restored-orrery ((wm saver) display path :session session)
                    (release-restore-hold wm)
                    (is-eventually (and (not (wm-held-p wm)) (in-wm (wm-windows *wm*)))
                                   "the window was never adopted")
                    (is-true (await-idle-after 0) "the WM never went idle")
                    (with-control-socket (server)
                      (is (equal before (seen server))
                          "the restart changed the session or the window's id")
                      (unwind-protect
                           (progn
                             (sb-posix:unlink display)
                             (setf listener (make-bound-socket display :listen t))
                             (is (not (equal session (river-session runtime display)))
                                 "the control: the path still has the old identity")
                             (is (equal before (seen server))
                                 "a socket put at the path renamed the running session"))
                        (when listener
                          (sb-bsd-sockets:socket-close listener))))))))))))))

(test a-restart-into-an-empty-context-takes-the-keyboard-from-the-hidden-window
  (with-saved-values (*default-rule* *new-window-policy*)
    (setf *default-rule* 'master-stack
          *new-window-policy* :after-focused)
    (with-session-directory
      (with-headless-river (display)
        (with-state-path (path)
          (let ((saved-octets nil)
                (file nil))
            (with-restored-orrery ((wm saver) display path)
              (release-restore-hold wm)
              (is-eventually (not (wm-held-p wm)) "the hold was never released")
              (multiple-value-bind (recording window) (spawn-recording-window)
                (setf file recording)
                (in-wm (switch-context "empty"))
                (is-true (wait-for (lambda ()
                                     (equal "empty" (first (file-context-names path)))))
                         "the file never named the empty context as current")
                (setf saved-octets (file-octets path))
                (in-wm (focus-window window))
                (is-eventually (eq window (in-wm (seat-focus (current-seat) (presented-cell))))
                               "the window never took the focus")
                (type-line display "a")
                (is-true (wait-for (lambda () (search "a" (typed-text file))))
                         "the first key never reached the window")))
            (put-octets path saved-octets)
            (with-restored-orrery ((wm saver) display path)
              (release-restore-hold wm)
              (is-true (wait-for (lambda ()
                                   (and (not (wm-held-p wm))
                                        (equal "empty" (in-wm (context-name (current-context)))))))
                       "the restart never made the empty context current")
              (type-line display "b")
              (sleep 1)
              (is (null (search "b" (typed-text file)))
                  "the hidden window got the key typed in the empty context: ~S"
                  (typed-text file))
              (is (search "a" (typed-text file))))))))))

(test hidden-pins-stay-hidden-across-a-restart
  ;; River's own hit test is the witness: a click at the tile's centre, which the
  ;; pin covers while it is shown.
  (with-saved-values (*default-rule* *new-window-policy*)
    (setf *default-rule* 'share-h
          *new-window-policy* :after-focused)
    (with-session-directory
      (with-headless-river (display)
        (with-state-path (path)
          (let (tile pin)
            (labels ((named (identifier)
                       (in-wm (find identifier (wm-windows *wm*)
                                    :key #'window-identifier :test #'equal)))
                     (toggle-pins () (toggle-show-tier :pinned))
                     (clicked-after (command)
                       ;; the identifier of the window the click lands on
                       (with-observer
                         (in-wm-settled (funcall command))
                         (click-window (named tile))
                         (let ((proxy (wait-for (lambda () (first (observed-interactions))))))
                           (in-wm (window-identifier (find proxy (wm-windows *wm*)
                                                           :key #'window-proxy)))))))
              (with-restored-orrery ((wm saver) display path)
                (release-restore-hold wm)
                (is-eventually (not (wm-held-p wm)) "the hold was never released")
                (destructuring-bind (first second)
                    (mapcar #'cdr (spawn-recording-windows 2))
                  (setf tile (window-identifier first)
                        pin (window-identifier second))
                  (with-virtual-pointer (display)
                    (is (equal pin (clicked-after
                                    (lambda ()
                                      (orrery.wm::remember-box second
                                                               (apply #'rect *float-box*))
                                      (pin))))
                        "the pin is not on screen")
                    (is (equal tile (clicked-after #'toggle-pins)) "not hidden")
                    (is (equal pin (clicked-after #'toggle-pins)) "not shown again")
                    (is (equal tile (clicked-after #'toggle-pins)) "not hidden again")))
                (is-true (await-file-state path (in-wm (state-snapshot wm)))
                         "the file never came to hold the hidden pins"))
              (with-restored-orrery ((wm saver) display path)
                (release-restore-hold wm)
                (is-eventually (and (not (wm-held-p wm)) (named tile) (named pin))
                               "the windows never came back")
                (with-virtual-pointer (display)
                  (is (equal tile (clicked-after (constantly nil))) "the restart showed the pin")
                  (is (equal pin (clicked-after #'toggle-pins))
                      "the pin did not come back with its tier"))))))))))

;;; A context's attributes (SL-048): a change to them alone is a change the
;;; saver must see, and a restart must give them back with the context.

(defun attribute-patch-of-the-current-context (patch)
  "Merge PATCH into the attributes of the current context through the WM's own
writer, on the WM thread, and answer the context's id."
  (multiple-value-bind (id merged)
      (in-wm (let ((context (current-context)))
               (values (context-id context)
                       (orrery.wm:merge-context-attributes *wm* context patch))))
    (is-true merged "the writer refused the patch")
    id))

(test metadata-only-context-attributes-reach-the-saver
  ;; nothing but the attribute merge changes: no window, rename or switch
  (with-state-path (path)
    (with-headless-river (display)
      (with-observer
        (with-restored-orrery ((wm saver) display path)
          (release-restore-hold wm)
          (is-eventually (not (wm-held-p wm)) "the hold was never released")
          (is-true (await-idle-after 0) "the WM never went idle")
          (let ((id (attribute-patch-of-the-current-context
                     '(("role" . "notes") ("tags" "a" "b")))))
            (is-eventually (equal '(("role" . "notes") ("tags" "a" "b"))
                                  (file-context-attributes path id))
                           "the attributes never reached the file: ~S"
                           (file-state-form path))
            (is-true (await-file-state path (in-wm (state-snapshot wm)))
                     "the file never came to hold the snapshot")))))))

(test restart-restores-context-attributes
  (with-session-directory
    (with-headless-river (display)
      (with-state-path (path)
        (let (id saved-octets)
          (with-restored-orrery ((wm saver) display path)
            (release-restore-hold wm)
            (is-eventually (not (wm-held-p wm)) "the hold was never released")
            (setf id (attribute-patch-of-the-current-context
                      '(("role" . "notes") ("tags" "a" "b"))))
            (is-eventually (file-context-attributes path id)
                           "the attributes never reached the file")
            (is-true (await-file-state path (in-wm (state-snapshot wm)))
                     "the file never came to hold the snapshot")
            (setf saved-octets (file-octets path)))
          (put-octets path saved-octets)
          (with-restored-orrery ((wm saver) display path)
            (is-true (wm-held-p wm) "publication is not held before the release")
            (release-restore-hold wm)
            (is-eventually (not (wm-held-p wm)) "the hold was never released")
            (let ((restored (in-wm (context-by-id wm id))))
              (is-true restored "the context did not come back with its id")
              (is (equal '(("role" . "notes") ("tags" "a" "b"))
                         (in-wm (context-extension-record restored)))
                  "the restored context has other attributes"))))))))
