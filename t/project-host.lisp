(in-package #:orrery/tests)

;;;; The project host (src/session/projects.lisp): loads of the registry that
;;;; overlap, fail, never return or outlive their WM, and what the user is told.
;;;; A declaration file waits where a test holds it (PASS-BARRIER).

(def-suite* project-host :in :unit)

;;; A WM that loads projects

(defmacro with-loading-wm ((&rest barriers) &body body)
  "Run BODY in a project site with a WM running, without river, and BARRIERS closed.
What the threads print, the compiler's notes on a declaration file included, is
dropped unless BODY's caller bound *ERROR-OUTPUT* (DIAGNOSTICS)."
  `(with-project-site
     (with-barriers ,barriers
       (with-running-wm ((make-spawnable (make-test-wm)))
         ,@body))))

(defun wire-call (name)
  "The decoded reply to a request for the shipped command or query NAME."
  (ask (request-line name) #'current-command-table))

(defun request-reload ()
  "Request a reload as a client does: NIL when it is scheduled, else the refusal."
  (let ((reply (wire-call "reload-project-registry")))
    (cond ((succeeded-p reply) nil)
          ((equal "refused" (err-of reply)) (gethash "message" reply))
          (t (fail "the reload was neither scheduled nor refused: ~S" reply)))))

(defun reload-status ()
  "What project-registry-status serves, as a list: state, path, generation, active
count and message, NIL for null."
  (let ((item (first (reply-items (wire-call "project-registry-status")))))
    (loop for key in '("state" "path" "generation" "active" "message")
          for value = (item-field item key)
          collect (if (eq value 'null) nil value))))

(defun reload-state () (first (reload-status)))
(defun reload-message () (fifth (reload-status)))

(defun await-state (state)
  "Wait until the newest load has ended in STATE."
  ;; each look is a call into the WM thread, so there is no need to wait longer
  (is-true (wait-for (lambda () (equal state (reload-state))) :interval 0.005)
           "the state never became ~A: ~S" state (reload-status)))

(defun reload-with (text)
  "Make TEXT the site's declaration file and request a reload."
  (write-text (site-path "projects.lisp") text)
  (is (null (request-reload))))

(defun reload-to (state text)
  (reload-with text)
  (await-state state))

(defun declared-past (barrier &rest ids)
  "The text of a declaration file that declares IDS once past BARRIER."
  (format nil "(orrery/tests::pass-barrier ~S)~%~A" barrier (apply #'declaring ids)))

(defun exported-files ()
  "The names of all that lies where the site's exports go, staged files included."
  (mapcar #'file-namestring
          (directory (site-path "exports/*.*") :resolve-symlinks nil)))

(defun is-published (generation &rest ids)
  "Check that the registry holds IDS as GENERATION, and that both exports do."
  (is (= generation (orrery.projects:registry-generation
                     (orrery.projects:registry-snapshot))))
  (is (equal ids (published-ids)))
  (dolist (type '("json" "toml"))
    (let ((text (file-text (site-export type))))
      (dolist (id ids)
        (is (search (format nil "~S" id) text) "~A lacks ~A: ~A" type id text)))))

(defun is-nothing-published ()
  (is (null (published-ids)))
  (is (null (exported-files))))

(defun current-host ()
  (wm-project-host *wm*))

(defmacro with-held-commits (&body body)
  "Run BODY with each commit held, inside the gate, at the barrier :COMMIT."
  `(with-steps-before ((orrery.projects:commit-project-reload (candidate)
                         (declare (ignore candidate))
                         (pass-barrier :commit)))
     ,@body))

;;; Requests and settings

(test a-reload-publishes-the-declared-projects
  (with-loading-wm ()
    (destructuring-bind (state path generation active message) (reload-status)
      (is (equal "idle" state))
      (is (equal (uiop:native-namestring (site-path "projects.lisp")) path))
      (is (equal '(0 0 nil) (list generation active message))))
    (reload-to "ready" "(define-project \"on\") (define-project \"off\" :active nil)")
    (is-published 1 "on" "off")
    (destructuring-bind (generation active message) (cddr (reload-status))
      (is (equal '(1 1) (list generation active)))
      (is (search "1 active project, generation 1" message)))
    (reload-to "ready" "")
    (is-published 2)))

(test a-setting-is-read-at-each-request
  "On the request, not by the load's thread, which is held before it does anything."
  (with-loading-wm (:started)
    (with-steps-before ((orrery.session::load-outcome (host load)
                          (declare (ignore host load))
                          (pass-barrier :started)))
      (let ((first-path (site-path "projects.lisp"))
            (second-path (site-path "elsewhere.lisp")))
        (reload-with (declaring "first"))
        (await-barrier :started)
        (write-text second-path (declaring "second"))
        (setf *project-registry-file* second-path
              *project-json-export-file* nil)
        (is (equal (list "loading" (uiop:native-namestring first-path))
                   (subseq (reload-status) 0 2)))
        (open-barrier :started)
        (await-state "ready")
        (is-published 1 "first")
        (is (null (request-reload)))
        (await-state "ready")
        (is (equal (uiop:native-namestring second-path) (second (reload-status))))
        (is (equal '("second") (published-ids)))
        (is (search "first" (file-text (site-export "json"))) "a NIL export was written")
        (is (search "second" (file-text (site-export "toml"))))))))

;;; Loads that overlap

(test a-later-load-overtakes-one-that-hangs
  "The first hangs in the compiler, as it expands a macro: a lock of the compiler's,
if it held one, would stop the second, which has a form to compile."
  (with-loading-wm (:hang)
    (reload-with (format nil "(let ((x 1))
                                (macrolet ((hang () (orrery/tests::pass-barrier :hang)))
                                  (hang))
                                x)~%~A"
                         (declaring "late")))
    (await-barrier :hang)
    (let ((late (project-loads)))
      (reload-to "ready" "(macrolet ((declared (id) `(define-project ,id)))
                            (let ((id \"overtaker\")) (declared id)))")
      (is-published 1 "overtaker")
      (let ((status (reload-status))
            (files (exported-files)))
        (open-barrier :hang)
        (await-project-loads late)
        (is (equal status (reload-status)) "the late load changed the status")
        (is-published 1 "overtaker")
        (is (equal files (exported-files)) "the late load left a file")))))

(test a-superseded-load-ends-unseen-while-the-later-one-reads
  "Whether it could publish or has failed: had it published, the later one would be
refused by the registry."
  (dolist (end (list (declaring "early") "(error \"early\")"))
    (with-loading-wm (:early :later)
      (reload-with (format nil "(orrery/tests::pass-barrier :early) ~A" end))
      (await-barrier :early)
      (let ((early (project-loads)))
        (reload-with (declared-past :later "later"))
        (await-barrier :later)
        (let ((status (reload-status)))
          (open-barrier :early)
          (await-project-loads early)
          (is (equal status (reload-status)))
          (is (null (published-ids))))
        (open-barrier :later)
        (await-state "ready")
        (is-published 1 "later")))))

(test at-most-two-loads-are-outstanding
  "A third request is refused and takes nothing from the second, which publishes. A
load that ends frees one place, its own."
  (with-loading-wm (:a :b :d)
    (reload-with (declared-past :a "a"))
    (await-barrier :a)
    (let ((a (project-loads)))
      (reload-with (declared-past :b "b"))
      (await-barrier :b)
      (is (search "unfinished" (request-reload)))
      (is (equal "loading" (reload-state)))
      (open-barrier :b)
      (await-state "ready")
      (is-published 1 "b")
      (reload-with (declared-past :d "d")) ; in b's place: a still holds its own
      (await-barrier :d)
      (is (search "unfinished" (request-reload)))
      (open-barrier :a)
      (await-project-loads a)
      (reload-to "ready" (declaring "e"))   ; in a's, though it was superseded
      (is-published 2 "e")
      (open-barrier :d)
      (await-project-loads)
      (is-published 2 "e")
      (is (equal "ready" (reload-state))))))

(test an-ended-load-has-given-up-its-place
  "Whoever sees a load end can request another at once: the thread is held just after
it posts what came of the load, and another still hangs."
  (with-loading-wm (:hang :posted)
    (reload-with (declared-past :hang "hung"))
    (await-barrier :hang)
    (is-fault-sound
     (with-fault ('orrery.session::post-now
                  :witness #'reload-state
                  :action (lambda () (pass-barrier :posted)))
       (reload-to "failed" "(error \"bad\")")
       (reload-to "ready" (declaring "retried"))
       (open-barrier :posted)
       (is-published 1 "retried")))))

(test a-request-during-a-commit-is-refused
  (with-loading-wm (:commit)
    (with-held-commits
      (reload-with (declaring "admitted"))
      (await-barrier :commit)
      (is (search "being published" (request-reload)))
      (is (equal "loading" (reload-state)) "the WM thread waits for the commit")
      (open-barrier :commit)
      (await-state "ready")
      (is-published 1 "admitted")
      (reload-to "ready" (declaring "next")))))

(test a-late-load-does-not-end-a-commit
  "A superseded load that fails while a later one commits leaves that one committing."
  (with-loading-wm (:late :commit)
    (reload-with "(orrery/tests::pass-barrier :late) (error \"late\")")
    (await-barrier :late)
    (let ((late (project-loads)))
      (with-held-commits
        (reload-with (declaring "admitted"))
        (await-barrier :commit)
        (open-barrier :late)
        (await-project-loads late)
        (is (search "being published" (request-reload)))
        (open-barrier :commit)
        (await-state "ready")
        (is-published 1 "admitted")))))

(test a-publication-by-others-supersedes-a-load
  (with-loading-wm (:hold)
    (reload-with (declared-past :hold "stale"))
    (await-barrier :hold)
    (write-text (site-path "other.lisp") (declaring "direct"))
    (orrery.projects:reload-projects :file (site-path "other.lisp"))
    (open-barrier :hold)
    (await-state "failed")
    (is (search "Generation 1" (reload-message)))
    (is (equal '("direct") (published-ids)))
    (is (null (exported-files)))
    (reload-to "ready" (declaring "retried"))
    (is-published 2 "retried")))

;;; Whatever a declaration file does

(test a-declaration-file-can-only-fail-its-own-load
  "Each of these fails the load, with a word of the cause, and leaves what was
published; none reaches the debugger, which would end this process, or the error log."
  (with-saved-values (*error-log* *report-contained*)
    (setf *error-log* (make-error-log)
          *report-contained* #'session-report)
    (with-loading-wm ()
      (reload-to "ready" (declaring "kept"))
      (loop for (text cause) in
            '(("(error \"boom\")" "boom")
              ("(define-project \"x\" :colour \"red\")" "red")
              ("(define-project \"x\"" "end of file")
              ("(break \"stop here\")" "stop here")
              ("(invoke-debugger (make-condition 'simple-error :format-control \"by hand\"))"
               "by hand")
              ("(signal 'sb-sys:interactive-interrupt)" "nterrupt")
              ("(throw 'nowhere nil)" "NOWHERE")
              ("(sb-thread:abort-thread)" "cut short")
              ("(labels ((deep (n) (1+ (deep (1+ n))))) (deep 0))" "EXHAUSTED"))
            do (reload-to "failed" text)
               (let ((message (reload-message)))
                 (is (search cause message) "~S gave ~S" text message)
                 (is (search (uiop:native-namestring (site-path "projects.lisp")) message))
                 (is (not (find #\Newline message))))
               (is-published 1 "kept"))
      (is (null (recent-errors)))
      (reload-to "ready" (declaring "after"))
      (is-published 2 "after"))))

(test a-load-whose-thread-cannot-start-fails
  (with-loading-wm ()
    (with-steps-before ((orrery.session::make-reporting-thread (name function)
                          (declare (ignore name function))
                          (error "orrery test: no more threads")))
      (loop repeat 3                    ; more than may be outstanding
            do (reload-to "failed" (declaring "a"))
               (is (search "no more threads" (reload-message)))))
    (reload-to "ready" (declaring "a"))))

(test a-load-that-cannot-reach-the-wm-thread-just-ends
  "River has gone, so asking it for a manage sequence signals. The error is contained:
a debugger would keep the WM's gate, which the teardown takes."
  (with-loading-wm ()
    (let ((debugged nil))
      (with-saved-values (sb-ext:*invoke-debugger-hook*)
        (setf sb-ext:*invoke-debugger-hook* (lambda (condition hook)
                                              (declare (ignore hook))
                                              (setf debugged condition)
                                              (sb-thread:abort-thread)))
        (with-steps-before ((orrery.session::post-now (wm item)
                              (declare (ignore wm item))
                              (error "orrery test: river is gone")))
          (is (equal '((:contained "reporting the load of the projects" simple-error))
                     (nth-value 1 (call-recording-global-reports
                                   (lambda ()
                                     (reload-with (declaring "published"))
                                     (await-project-loads))))))))
      (is (null debugged))
      (is (equal '("published") (published-ids))))))

;;; The end of a host

(test a-retired-host-publishes-nothing
  "Closing does not wait for a file that is still loading, and what that declares is
dropped, its staged files too. The host of a later WM is not held up."
  (with-project-site
    (with-barriers (:hang)
      (with-running-wm ((make-spawnable (make-test-wm)))
        (reload-with (declared-past :hang "late"))
        (await-barrier :hang)
        (is (eq t (orrery.session::close-project-host (current-host)))))
      (let ((late (project-loads)))
        (with-running-wm ((make-spawnable (make-test-wm)))
          (is (equal "idle" (reload-state)))
          (open-barrier :hang)
          (await-project-loads late)
          (is-nothing-published)
          (reload-to "ready" (declaring "successor"))
          (is-published 1 "successor"))))))

(test a-later-host-loads-while-an-earlier-one-hangs
  (with-project-site
    (with-barriers (:hang)
      (with-running-wm ((make-spawnable (make-test-wm)))
        (reload-with (declared-past :hang "late"))
        (await-barrier :hang)
        (orrery.session::close-project-host (current-host)))
      (with-running-wm ((make-spawnable (make-test-wm)))
        (reload-to "ready" (declaring "successor"))
        (reload-to "ready" (declaring "again")))
      (open-barrier :hang)
      (await-project-loads)
      (is-published 2 "again"))))

(defmacro with-session-loading ((finish) text &body body)
  "Run BODY in a session started without river (WITH-STARTABLE-SESSION) whose WM
thread has requested a load of TEXT; FINISH lets river end it."
  (let ((log (gensym "LOG")) (requested (gensym "REQUESTED")))
    `(let ((,requested nil))
       (write-text (site-path "projects.lisp") ,text)
       (with-startable-session (,log ,finish)
         (with-steps-before ((wl:wl-display-dispatch (display)
                               (declare (ignore display))
                               (unless (shiftf ,requested t)
                                 (request-project-load *wm*))))
           (start)
           ,@body)))))

(test a-stop-waits-for-a-commit-and-the-wm-thread-does-not
  "River ends the session during a commit: the WM thread tears down and ends. The
stop that waited for it goes on to close the host's gate, which the commit holds,
and returns once the projects are published."
  (with-project-site
    (with-barriers (:commit)
      (let ((gate nil)
            (stopping (sb-thread:make-semaphore))
            (closing (sb-thread:make-semaphore)))
        (with-steps-before ((call-in-wm (function &key timeout)
                              (declare (ignore function timeout))
                              (sb-thread:signal-semaphore stopping))
                            (close-gate (closed)
                              (when (eq closed gate) (sb-thread:signal-semaphore closing))))
          (with-held-commits
            (with-session-loading (finish) (declaring "admitted")
              (await-barrier :commit)
              (setf gate (orrery.session::project-host-gate (current-host)))
              (let ((stopper (sb-thread:make-thread
                              (lambda () (list (stop) (published-ids))))))
                ;; the stop has its WM before river's finish clears *WM*
                (is-true (sb-thread:wait-on-semaphore stopping :timeout 5))
                (finish)
                (is (null *wm*) "the WM thread waited for the commit")
                (is-true (sb-thread:wait-on-semaphore closing :timeout 5)
                         "the stop does not close the gate")
                (open-barrier :commit)
                (is (equal '(:stopped ("admitted")) (result-of stopper)))
                (is-published 1 "admitted")))))))))

(test a-session-that-river-ends-retires-its-host
  "No stop is called, and the load is still reading its file."
  (with-project-site
    (with-barriers (:hang)
      (with-session-loading (finish) (declared-past :hang "late")
        (await-barrier :hang)
        (finish)
        (open-barrier :hang)
        (await-project-loads)
        (is-nothing-published)))))

(test the-wait-for-a-commit-has-an-end
  (with-loading-wm (:commit)
    (with-held-commits
      (reload-with (declaring "stuck"))
      (await-barrier :commit)
      (multiple-value-bind (closed report)
          (call-capturing-report
           (lambda ()
             (orrery.session::close-project-host (current-host) :timeout 0)))
        (is (null closed))
        (is (search "publishing the projects" report))))))

;;; What the user is told

(defun call-with-diagnostics (function)
  "Call FUNCTION with what the WM and its loads say going to a string stream, and a
function that answers what they have said."
  (let ((said (make-string-output-stream))
        (text ""))
    (let ((*error-output* said))
      (funcall function
               (lambda ()
                 (setf text (uiop:strcat text (get-output-stream-string said))))))))

(defun notified (message)
  "The arguments noctalia is run with to show MESSAGE."
  (list "msg" "notification-show" "orrery" message))

(defun notifications-sent ()
  "The arguments of each noctalia run that was to show a notification, in order."
  (remove "notification-show" (recorded-noctalia-calls *project-site*)
          :key #'second :test-not #'equal))

(defun is-notified (&rest messages)
  "Check that noctalia has been run to show MESSAGES, and no more, in order."
  (is-eventually (<= (length messages) (length (notifications-sent))))
  (is (equal (mapcar #'notified messages) (notifications-sent))))

(test an-ended-load-is-said-and-notified
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       (reload-to "ready" (declaring "a" "b"))
       (let ((ready (reload-message)))
         (is (search "2 active projects, generation 1" ready))
         (is-notified ready)
         (reload-to "failed" "(error \"it's $HOME; `x`\")")
         (let ((failed (reload-message)))
           (is-notified ready failed)
           (dolist (message (list ready failed))
             (is (search (format nil "orrery: ~A~%" message) (funcall said))))))))))

(test a-failed-export-names-what-was-replaced
  (with-loading-wm ()
    (ensure-directories-exist (uiop:ensure-directory-pathname (site-export "json")))
    (reload-to "failed" (declaring "a"))
    (let ((message (reload-message)))
      (dolist (path (list (site-path "projects.lisp") (site-export "json")
                          (site-export "toml")))
        (is (search (uiop:native-namestring path) message)))
      (is-notified message))
    (is (null (published-ids)))
    (setf *project-json-export-file* (site-export "json2"))
    (reload-to "ready" (declaring "a"))))

(test no-file-is-a-failure-only-when-a-reload-asks-for-one
  "At startup it is said on stderr alone; the notification of the reload after it is
the first."
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       (let ((path (uiop:native-namestring (site-path "projects.lisp"))))
         (orrery.session::request-initial-project-load *wm*)
         (await-state "no-file")
         (is (search path (reload-message)))
         (is (search (reload-message) (funcall said)))
         (is (null (request-reload)))
         (await-state "failed")
         (is (search path (reload-message)))
         (is-notified (reload-message))
         (is-nothing-published))))))

(test a-load-that-succeeds-at-startup-is-not-notified
  "It is said on stderr alone; the notification of the reload after it is the first."
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       (write-text (site-path "projects.lisp") (declaring "a"))
       (orrery.session::request-initial-project-load *wm*)
       (await-state "ready")
       (is (search (reload-message) (funcall said)))
       (reload-to "ready" (declaring "a" "b"))
       (is-notified (reload-message))))))

(test a-bad-file-at-startup-is-a-failure
  (with-loading-wm ()
    (write-text (site-path "projects.lisp") "(error \"boom\")")
    (orrery.session::request-initial-project-load *wm*)
    (await-state "failed")
    (is-notified (reload-message))))

(test a-load-is-ready-whatever-becomes-of-its-notification
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       (with-environment-variable ("PATH" (directory-of (site-path "nowhere/x")))
         (reload-to "ready" (declaring "absent"))
         (is (not (search "notification" (funcall said)))
             "an absent noctalia is reported"))
       (write-script (site-path "bin/noctalia")
                     (format nil "echo \"$WAYLAND_DISPLAY\" >'~A'; exit 1"
                             (uiop:native-namestring (site-path "ran"))))
       (reload-to "ready" (declaring "failing"))
       (is-eventually (equal (format nil "wayland-9~%") (file-text (site-path "ran")))
                      "noctalia did not get the session's display")
       (with-steps-before ((uiop:launch-program (command &rest options)
                             (declare (ignore command options))
                             (error "orrery test: no process")))
         (reload-to "ready" (declaring "unlaunched")))
       (is (search "no notification was sent: orrery test: no process" (funcall said)))
       (is (equal '("unlaunched") (published-ids)))))))

;;; What orrery says itself when noctalia cannot

(defun call-with-messages-recorded (function)
  "Call FUNCTION with a function that answers the texts orrery has shown on its own
surface (SHOW-MESSAGE) since the last such call, oldest first, once every noctalia
has answered or been given up on."
  (let ((texts '()))
    (with-steps-before ((show-message (wm text)
                          (declare (ignore wm))
                          (push text texts)))
      (funcall function
               (lambda ()
                 (await-notifications)
                 (call-in-wm (constantly nil)) ; what they posted has run
                 (nreverse (shiftf texts '())))))))

(defun report-in-wm (message)
  "Report MESSAGE to the user on the WM thread, as a command does."
  (call-in-wm (lambda () (report-to-user message))))

(defun write-waiting-noctalia ()
  "Make the site's noctalia one that succeeds only once ANSWER-NOCTALIA is called."
  (sb-posix:mkfifo (uiop:native-namestring (site-path "answer")) #o600)
  (write-script (site-path "bin/noctalia")
                (format nil "read line <'~A'" (uiop:native-namestring (site-path "answer")))))

(defun answer-noctalia ()
  "Let the waiting noctalia succeed, and wait until it has."
  ;; open for both directions, which waits for no reader: there is none if it has ended
  (with-open-file (answer (site-path "answer") :direction :io :if-exists :overwrite)
    (write-line "shown" answer)
    (finish-output answer)
    (await-notifications)))

(test what-noctalia-cannot-show-orrery-shows-once
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       (call-with-messages-recorded
        (lambda (shown)
          (let ((before (live-children)))
            (report-in-wm "recorded")
            (is (null (funcall shown)) "noctalia showed it, and so did orrery")
            (with-environment-variable ("PATH" (directory-of (site-path "nowhere/x")))
              (report-in-wm "missing"))
            (is (equal '("missing") (funcall shown)))
            (with-steps-before ((uiop:launch-program (command &rest options)
                                  (declare (ignore command options))
                                  (error "orrery test: no process")))
              (report-in-wm "unlaunched"))
            (is (equal '("unlaunched") (funcall shown)))
            (write-script (site-path "bin/noctalia") "exit 1")
            (report-in-wm "failed")
            (is (equal '("failed") (funcall shown)))
            (write-waiting-noctalia)
            (report-in-wm "slow")
            (is (set-difference (live-children) before)
                "the WM thread waited for noctalia")
            (answer-noctalia)
            (is (null (funcall shown)) "an answer in time was not taken")
            (with-steps-before ((orrery.session::make-reporting-thread (name function)
                                  (declare (ignore name function))
                                  (error "orrery test: no more threads")))
              (report-in-wm "unwatched"))
            (await-children before)     ; it cannot show the message too
            (is (equal '("unwatched") (funcall shown)))
            (setf *notification-wait* 1/20)
            (report-in-wm "silent")
            (is (equal '("silent") (funcall shown)))
            (is (subsetp (live-children) before)
                "a noctalia given up on can still show the message")
            (is (search "orrery: silent" (funcall said))))))))))

(defun write-noctalia-in-dnd (state)
  "Make the site's noctalia one that answers STATE when asked for its Do Not Disturb,
and that keeps the message of a notification in the site's file sent."
  (write-script (site-path "bin/noctalia")
                (format nil "case \"$2\" in
notification-dnd-status) echo ~A ;;
notification-show) echo \"$4\" >>'~A' ;;
esac" state (uiop:native-namestring (site-path "sent")))))

(test what-is-urgent-orrery-shows-when-noctalia-would-hide-it
  (flet ((sent ()
           (when (probe-file (site-path "sent"))
             (uiop:read-file-lines (site-path "sent"))))
         (report (message &rest options)
           (call-in-wm (lambda () (apply #'report-to-user message options)))
           (await-notifications)))
    (call-with-diagnostics
     (lambda (said)
       (declare (ignore said))
       (with-loading-wm ()
         (call-with-messages-recorded
          (lambda (shown)
            (write-noctalia-in-dnd "on")
            (report "urgent" :urgent t)
            (is (equal '("urgent") (funcall shown)))
            (is (null (sent)) "noctalia was sent it as well")
            (report "routine")
            (is (null (funcall shown)) "a routine report broke Do Not Disturb")
            (is (equal '("routine") (sent)))
            (write-noctalia-in-dnd "off")
            (report "urgent" :urgent t)
            (is (null (funcall shown)) "noctalia showed it, and so did orrery")
            (is (equal '("routine" "urgent") (sent))))))))))

(test passthrough-is-reported-also-in-do-not-disturb
  (call-with-passthrough-reported
   (lambda (said)
     (declare (ignore said))
     (call-with-messages-recorded
      (lambda (shown)
        (write-noctalia-in-dnd "on")
        (enter-and-await '*test-passthrough*)
        (is (equal '("passthrough: every key goes to the window; Super+F9 leaves")
                   (funcall shown))))))))

(defun call-with-context-names-shown (function &optional (wm (make-test-wm
                                                              :contexts '((:name "other")))))
  "Call FUNCTION, where a switch of context shows its name, with WM running, by default
one whose contexts are a blank one, current, and one called other."
  (with-project-site
    (with-running-wm ((make-spawnable wm))
      (with-saved-values (*show-context-name*)
        (setf *show-context-name* t)
        (call-in-wm (lambda ()
                      (add-state-subscriber *wm* (context-name-subscriber *wm*))))
        (call-in-wm (constantly nil))   ; the first state is published
        (funcall function)))))

(defun call-and-await-shown (function)
  "Call FUNCTION on the WM thread, and wait until every noctalia run has answered."
  (call-in-wm function)
  (call-in-wm (constantly nil))         ; the change is published
  (await-notifications))

(defun switch-and-await (context)
  "CALL-AND-AWAIT-SHOWN a switch to CONTEXT."
  (call-and-await-shown (lambda () (switch-context context))))

(defun context-messages-shown ()
  "What each noctalia run of the project site showed, in order."
  (mapcar (lambda (call) (first (last call))) (recorded-noctalia-calls *project-site*)))

(test a-switch-shows-the-context-s-name-by-noctalia
  (call-with-context-names-shown
   (lambda ()
     (is (null (context-messages-shown)) "a name was shown before any switch")
     (switch-and-await "other")
     (is (equal '("msg" "osd-show") (subseq (first (recorded-noctalia-calls *project-site*))
                                            0 2)))
     (switch-and-await 2)
     (switch-and-await 2)
     (is (equal '("other" "2") (context-messages-shown)))
     (setf *show-context-name* nil)
     (switch-and-await "other")
     (is (equal '("other" "2") (context-messages-shown))
         "a name was shown with the option off"))))

(test a-hold-and-a-jump-that-releases-it-each-show-one-message
  (let* ((x (first (adopted-windows :x)))
         (wm (register-windows (two-monitor-wm :contexts '((:name "other"))) x)))
    (tile-last (cell-of wm "other" "DP-1") x)
    (call-with-context-names-shown
     (lambda ()
       (with-saved-values (*jump-behind-hold*)
         (setf *jump-behind-hold* :release)
         (call-and-await-shown #'toggle-hold)
         (call-and-await-shown #'toggle-hold)
         (is (equal '("1 held" "1 released") (context-messages-shown)))
         (call-and-await-shown #'toggle-hold)
         (call-and-await-shown (lambda () (focus-window x (find-context *wm* "other"))))
         (is (equal '("1 held" "1 released" "1 held" "1 released")
                    (context-messages-shown)))))
     wm)))

(test a-context-s-name-that-noctalia-cannot-show-orrery-shows
  (call-with-context-names-shown
   (lambda ()
     (call-with-messages-recorded
      (lambda (shown)
        (write-script (site-path "bin/noctalia") "exit 1")
        (switch-and-await "other")
        (is (equal '("other") (funcall shown))))))))

(defvar *test-passthrough*
  (keymap-bind (keymap-bind (empty-keymap :exit :sticky :cancel-p nil :eats-p nil)
                            (parse-key "Super+F9") 'leave-keymap)
               (parse-key "Super+F8") 'other)
  "A passthrough keymap that one of its two keys leaves.")

(defun call-with-passthrough-reported (function)
  "Call FUNCTION, with a function that answers what was said on stderr, where a
passthrough keymap that comes up is reported, in a running WM."
  (call-with-diagnostics
   (lambda (said)
     (with-loading-wm ()
       ;; the stubbed river makes no binding objects, so a change of keys destroys none
       (call-with-definitions
        `((orrery.wm::destroy-binding-object . ,(constantly nil)))
        (lambda ()
          (call-in-wm (lambda ()
                        (add-state-subscriber *wm* (passthrough-subscriber *wm*))))
          (call-in-wm (constantly nil)) ; the first state is published
          (funcall function said)))))))

(defun enter-and-await (keymap)
  "CALL-AND-AWAIT-SHOWN the entering of KEYMAP, a symbol."
  (call-and-await-shown (lambda () (enter-keymap keymap))))

(test passthrough-is-reported-with-the-key-that-leaves-it
  (with-saved-values (*test-passthrough*)
    (call-with-passthrough-reported
     (lambda (said)
       (let* ((message "passthrough: every key goes to the window")
              (with-key (uiop:strcat message "; Super+F9 leaves")))
         (enter-and-await '*test-sticky-keymap*)
         (is-notified)
         (enter-and-await '*test-passthrough*)
         (call-and-await-shown #'leave-keymap)
         (is-notified with-key)
         (is (search with-key (funcall said)))
         (setf *test-passthrough* (keymap-unbind *test-passthrough* (parse-key "Super+F9")))
         (enter-and-await '*test-passthrough*)
         (is-notified with-key message))))))

(defvar *test-no-longer-a-keymap* :neither "What held a keymap when its mode was entered.")

(test a-mode-whose-variable-holds-no-keymap-any-more-is-not-reported
  (let ((root (event-snapshot)))
    (finishes (funcall (passthrough-subscriber nil)
                       root
                       (snapshot-with root :keymap
                                      (keymap-fact '*test-no-longer-a-keymap*))))))

(test a-report-with-nowhere-to-show-it-is-said-on-stderr
  "Without a WM, with one that has stopped, and with one that river has just left."
  (with-project-site
    (with-environment-variable ("PATH" (directory-of (site-path "nowhere/x")))
      (flet ((said (wm)
               (nth-value 1 (call-capturing-report
                             (lambda () (report-to-user "alone" :wm wm))))))
        (is (equal (format nil "orrery: alone~%") (said nil)))
        (let ((stopped (make-spawnable (make-test-wm))))
          (close-gate (wm-gate stopped))
          (is (equal (format nil "orrery: alone~%") (said stopped)))
          (is (null (take-all (wm-mailbox stopped)))))
        (with-steps-before ((orrery.session::post-now (wm item)
                              (declare (ignore wm item))
                              (error "orrery test: river is gone")))
          (is (search "orrery: alone" (said (make-spawnable (make-test-wm))))))))))

(test the-noctalia-that-was-found-is-the-one-run
  "It goes away between the look-up and the launch: nothing is run in its place."
  (with-loading-wm ()
    (let ((ran (site-path "ran")))
      (write-script (ensure-directories-exist (site-path "later/noctalia"))
                    (format nil ">'~A'" (uiop:native-namestring ran)))
      (with-environment-variable
          ("PATH" (format nil "~A:~A:~A" (directory-of (site-path "bin/noctalia"))
                          (directory-of (site-path "later/noctalia"))
                          (uiop:getenv "PATH")))
        (with-steps-before ((uiop:launch-program (command &rest options)
                              (declare (ignore command options))
                              (delete-file (site-path "bin/noctalia"))))
          (reload-to "ready" (declaring "a")))
        (await-children)
        (is (null (probe-file (site-path "bin/noctalia"))) "nothing was launched")
        (is (null (probe-file ran)) "the noctalia after it on PATH was run")))))

(test only-a-program-is-found-on-path
  "Neither a directory, a file that cannot be run, nor a relative entry's file."
  (with-project-site
    (ensure-directories-exist (site-path "directory/tool/"))
    (write-text (site-path "plain/tool") "")
    (write-script (ensure-directories-exist (site-path "real/tool")) "")
    (flet ((found (&rest entries)
             (with-environment-variable ("PATH" (format nil "~{~A~^:~}" entries))
               (orrery.session::program-on-path "tool")))
           (entry (name) (directory-of (site-path (uiop:strcat name "/tool")))))
      (is (null (found (entry "directory") (entry "plain") (entry "missing"))))
      (uiop:with-current-directory (*project-site*)
        (is (null (found "" "real"))))
      (is (equal (uiop:native-namestring (site-path "real/tool"))
                 (found (entry "directory") (entry "plain") (entry "real")))))))

(defun default-project-paths ()
  "The three settings, as namestrings, after USE-DEFAULT-PROJECT-PATHS."
  (use-default-project-paths)
  (mapcar #'uiop:native-namestring
          (list *project-registry-file* *project-json-export-file*
                *project-toml-export-file*)))

(test project-paths-follow-the-running-environment
  (with-saved-values (*project-registry-file* *project-json-export-file*
                      *project-toml-export-file*)
    (call-with-environment-variables
     '(("HOME" . "/nowhere/home") ("XDG_CONFIG_HOME") ("XDG_CACHE_HOME"))
     (lambda ()
       (is (equal '("/nowhere/home/.config/projects/projects.lisp"
                    "/nowhere/home/.cache/orrery/projects.json"
                    "/nowhere/home/.cache/orrery/projects.toml")
                  (default-project-paths)))))
    (call-with-environment-variables
     '(("XDG_CONFIG_HOME" . "/nowhere/config") ("XDG_CACHE_HOME" . "/nowhere/cache"))
     (lambda ()
       (is (equal '("/nowhere/config/projects/projects.lisp"
                    "/nowhere/cache/orrery/projects.json"
                    "/nowhere/cache/orrery/projects.toml")
                  (default-project-paths)))))
    ;; what init.lisp sets afterwards is what a load reads
    (setf *project-registry-file* "/nowhere/mine.lisp")
    (is (equal "/nowhere/mine.lisp"
               (orrery.session::project-load-path
                (orrery.session::requested-load nil))))))
