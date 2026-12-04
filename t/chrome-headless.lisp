(in-package #:orrery/tests)

;;; Chrome on a real river connection (design § Verification → Headless river
;;; test, steps 1 and 2; SL-005 PHASE-10 EX-7, EX-8, EX-11). A session that
;;; survives with no chrome would pass a liveness check, so the test witnesses
;;; chrome directly: the live table's keys, river releasing a replaced buffer,
;;; and the order of the requests orrery sends, read from the request observer.

(def-suite* chrome-headless :in :integration)

;;; Reading the request record. Chrome objects are known from the requests
;;; that create them, not from the live table, so a surface destroyed since is
;;; still covered. Each problem function is pure: it answers a list of
;;; strings, empty when the property holds, so a negative control can run it
;;; on any record.

(defparameter *commit* 'com.andrewsoutar.cl-wayland-client:wl-surface-commit)

(defparameter *attach* 'com.andrewsoutar.cl-wayland-client:wl-surface-attach)

(defparameter *chrome-role-requests*
  '(rwm:river-window-v1-get-decoration-above
    rwm:river-window-manager-v1-get-shell-surface)
  "The requests that give a wl_surface a chrome role, each recorded as (REQUEST
PROXY ROLE SURFACE): a ring strip's decoration, a tab bar's shell surface.")

(defparameter *sync-requests*
  '(rwm:river-decoration-v1-sync-next-commit
    rwm:river-shell-surface-v1-sync-next-commit)
  "The sync_next_commit request of each chrome role.")

(defun chrome-roles (entries)
  "An EQ hash table from each chrome role ENTRIES create to its wl_surface."
  (let ((roles (make-hash-table :test 'eq)))
    (loop for (request nil role surface) in entries
          when (member request *chrome-role-requests*)
            do (setf (gethash role roles) surface))
    roles))

(defun wm-thread-requests (entries)
  "ENTRIES without manage_dirty, the one request other threads send (IN-WM,
REFRESH). Its entry can land between two of the WM thread's entries, which that
thread sent with nothing between them."
  (remove 'rwm:river-window-manager-v1-manage-dirty entries :key #'first))

(defun entry-before (entry entries)
  "The entry before ENTRY, one of ENTRIES (compared with EQ), or nil."
  (loop for (previous next) on entries
        when (eq next entry) return previous))

(defun entry-after (entry entries)
  "The entry after ENTRY, one of ENTRIES (compared with EQ), or nil."
  (second (member entry entries :test #'eq)))

(defun request-on-p (entry request proxy)
  "True when ENTRY records REQUEST sent on PROXY."
  (and (eq request (first entry)) (eq proxy (second entry))))

(defun sync-of-p (entry surface roles)
  "True when ENTRY records sync_next_commit on the role ROLES gives SURFACE."
  (and (member (first entry) *sync-requests*)
       (eq surface (gethash (second entry) roles))))

(defun sync-commit-problems (entries)
  "What breaks RV-017 F-3's ordering in the request record ENTRIES: every
wl-surface-commit on a chrome surface inside a render bracket comes straight
after sync_next_commit on that surface's role; every sync_next_commit comes
straight before a commit on its role's surface, so before render-finish; and
at least one chrome commit lies in a render bracket, so a record without
chrome fails. An emit-buffer that sends attach, damage and commit with no
sync fails the first."
  (let* ((entries (wm-thread-requests entries))
         (roles (chrome-roles entries))
         (surfaces (loop for surface being the hash-values of roles collect surface))
         (commits (remove-if-not (lambda (entry)
                                   (and (eq *commit* (first entry))
                                        (member (second entry) surfaces)))
                                 entries))
         (bracketed (remove-if-not (lambda (entry) (in-render-bracket-p entry entries))
                                   commits))
         (problems '()))
    (unless bracketed
      (push "no wl_surface.commit on a chrome surface lies in a render bracket" problems))
    (dolist (commit bracketed)
      (let ((previous (entry-before commit entries)))
        (unless (sync-of-p previous (second commit) roles)
          (push (format nil "~S follows ~S, not its role's sync_next_commit"
                        commit previous)
                problems))))
    (dolist (sync (remove-if-not (lambda (entry) (member (first entry) *sync-requests*))
                                 entries))
      (let ((surface (gethash (second sync) roles))
            (next (entry-after sync entries)))
        (unless (and surface (request-on-p next *commit* surface))
          (push (format nil "~S is followed by ~S, not a commit on its surface ~S"
                        sync next surface)
                problems))))
    (nreverse problems)))

(defun null-attach-problems (entries unmapped-surfaces)
  "What breaks RV-018 F-2 in the request record ENTRIES: every wl-surface-attach
with a null buffer (an emit with no buffer) lies in a render bracket and comes
straight before sync_next_commit on its surface's role and then a commit; at
least one was sent; and each of UNMAPPED-SURFACES, chrome surfaces a tree edit
took out of the live table, got one. An emit-buffer that sends no attach when
BUFFER is nil fails the last two."
  (let* ((entries (wm-thread-requests entries))
         (roles (chrome-roles entries))
         (null-attaches (remove-if-not (lambda (entry)
                                         (and (eq *attach* (first entry))
                                              (null (third entry))))
                                       entries))
         (problems '()))
    (unless null-attaches
      (push "no wl_surface.attach with a null buffer was sent" problems))
    (dolist (attach null-attaches)
      (let* ((surface (second attach))
             (sync (entry-after attach entries))
             (commit (entry-after sync entries)))
        (unless (in-render-bracket-p attach entries)
          (push (format nil "~S lies in no render bracket" attach) problems))
        (unless (and (sync-of-p sync surface roles)
                     (request-on-p commit *commit* surface))
          (push (format nil "~S is followed by ~S and ~S, not its role's ~
                             sync_next_commit and a commit"
                        attach sync commit)
                problems))))
    (dolist (surface unmapped-surfaces)
      (unless (find surface null-attaches :key #'second)
        (push (format nil "the unmapped surface ~S got no null attach" surface)
              problems)))
    (nreverse problems)))

(defun check-no-problems (problems what)
  "Check that PROBLEMS, strings, is empty; report the first few, naming WHAT."
  (is (null problems) "~A: ~D problem~:P~{~%  ~A~}" what (length problems)
      (subseq problems 0 (min 5 (length problems)))))

(defun check-syncs-pair-with-commits (entries)
  "Check RV-017 F-3's ordering over ENTRIES (SYNC-COMMIT-PROBLEMS)."
  (check-no-problems (sync-commit-problems entries) "sync_next_commit and commit"))

(defun check-null-attaches (entries unmapped-surfaces)
  "Check RV-018 F-2's null attaches over ENTRIES (NULL-ATTACH-PROBLEMS)."
  (check-no-problems (null-attach-problems entries unmapped-surfaces) "null attach"))

(defun window-strip-objects (window-proxy entries)
  "The roles and wl_surfaces of the ring strips ENTRIES create for the window
WINDOW-PROXY."
  (loop for (request proxy role surface) in entries
        when (and (eq request 'rwm:river-window-v1-get-decoration-above)
                  (eq proxy window-proxy))
          append (list role surface)))

(defun check-nothing-sent-after-reap (window-proxy entries)
  "Check that ENTRIES create ring strips for the window WINDOW-PROXY, reap it
\(river_window_v1.destroy on it), hold a render sequence after the reap, and
send no request on those strips' surfaces or roles after it."
  (let* ((objects (window-strip-objects window-proxy entries))
         (reap (find-if (lambda (entry)
                          (request-on-p entry 'rwm:river-window-v1-destroy window-proxy))
                        entries :from-end t))
         (after (rest (member reap entries :test #'eq)))
         (late (remove-if-not (lambda (entry) (member (second entry) objects)) after)))
    (is (<= 8 (length objects))
        "the closed window got ~D ring-strip objects, not 4 surfaces and 4 roles"
        (length objects))
    (is-true reap "the closed window was never destroyed")
    (is (find :render-start after :key #'first) "no render sequence followed the reap")
    (is (null late) "sent on the closed window's strips after its reap: ~S" late)))

;;; Destruction order (RV-019 F-2): a surface river may still show is removed in
;;; two steps, the null attach and, a render later, the destroy; a closed
;;; window's strips are destroyed before the window itself.

(defparameter *surface-destroy* 'com.andrewsoutar.cl-wayland-client:wl-surface-destroy)

(defun destroy-entry (request proxy entries)
  "The entry of ENTRIES that records REQUEST sent on PROXY, or nil."
  (find-if (lambda (entry) (request-on-p entry request proxy)) entries))

(defun bracket-index (entry entries)
  "The position of the render bracket of ENTRIES holding ENTRY, or nil."
  (position-if (lambda (bracket) (member entry bracket :test #'eq))
               (render-brackets entries)))

(defun entry-position (entry entries)
  "The position of ENTRY in ENTRIES (compared with EQ)."
  (position entry entries :test #'eq))

(defun two-step-removal-problems (entries surface)
  "What breaks the two-step removal of the tab bar wl_surface SURFACE in the
request record ENTRIES: the shell-surface role destroy comes before the
wl_surface destroy, and that destroy lies in a later render bracket than the
null attach. A record with no null attach or no destroy fails."
  (let* ((entries (wm-thread-requests entries))
         (role (loop for role being the hash-keys of (chrome-roles entries)
                       using (hash-value role-surface)
                     when (eq role-surface surface) return role))
         (attach (find-if (lambda (entry)
                            (and (eq *attach* (first entry)) (eq surface (second entry))
                                 (null (third entry))))
                          entries))
         (destroy (destroy-entry *surface-destroy* surface entries))
         (role-destroy (and role (destroy-entry 'rwm:river-shell-surface-v1-destroy
                                                role entries)))
         (problems '()))
    (unless attach (push "the removed bar got no null attach" problems))
    (unless destroy (push "the removed bar's wl_surface was never destroyed" problems))
    (unless role-destroy (push "the removed bar's shell surface was never destroyed" problems))
    (when (and attach destroy)
      (let ((attached (bracket-index attach entries))
            (destroyed (bracket-index destroy entries)))
        (unless (and attached destroyed (< attached destroyed))
          (push (format nil "the destroy is in render bracket ~S, not one after the null attach's ~S"
                        destroyed attached)
                problems))))
    (when (and destroy role-destroy
               (> (entry-position role-destroy entries) (entry-position destroy entries)))
      (push "the wl_surface was destroyed before its role" problems))
    (nreverse problems)))

(defun reap-destroy-problems (window-proxy entries)
  "What breaks the reap's order in the request record ENTRIES for the window
WINDOW-PROXY: each of its strips' roles and wl_surfaces is destroyed before the
window's last river_window_v1.destroy, each role before its surface."
  (let* ((entries (wm-thread-requests entries))
         (objects (window-strip-objects window-proxy entries))
         (reap (find-if (lambda (entry)
                          (request-on-p entry 'rwm:river-window-v1-destroy window-proxy))
                        entries :from-end t))
         (problems '()))
    (unless reap (push "the window was never destroyed" problems))
    (loop for (role surface) on objects by #'cddr
          do (let ((role-destroy (destroy-entry 'rwm:river-decoration-v1-destroy role entries))
                   (destroy (destroy-entry *surface-destroy* surface entries)))
               (cond ((not (and role-destroy destroy))
                      (push (format nil "strip ~S/~S: role destroy ~S, surface destroy ~S"
                                    role surface role-destroy destroy)
                            problems))
                     (t
                      (when (> (entry-position role-destroy entries)
                               (entry-position destroy entries))
                        (push (format nil "strip ~S: surface destroyed before its role" surface)
                              problems))
                      (when (and reap (> (entry-position destroy entries)
                                         (entry-position reap entries)))
                        (push (format nil "strip ~S: destroyed after the window" surface)
                              problems))))))
    (nreverse problems)))

(defun check-destruction-order (window-proxy bar-surface entries)
  "Check the two-step removal of BAR-SURFACE and the reap of WINDOW-PROXY's
strips over ENTRIES."
  (check-no-problems (two-step-removal-problems entries bar-surface) "two-step removal")
  (check-no-problems (reap-destroy-problems window-proxy entries) "reap destroy order"))

;;; The pure checks against hand-written records: each accepts a well-ordered
;;; record and rejects the candidates of the negative controls. No river.

(defun emit-entries (role surface buffer &key (sync t) (attach t))
  "The entries an emit-buffer sends for SURFACE, a decoration with ROLE: attach
BUFFER, damage unless BUFFER is nil, sync_next_commit, commit. SYNC nil leaves
out the sync and ATTACH nil the attach, as the controls' candidates do."
  (append (when attach (list (list *attach* surface buffer 0 0)))
          (when buffer
            (list (list 'com.andrewsoutar.cl-wayland-client:wl-surface-damage surface 0 0 4 4)))
          (when sync (list (list 'rwm:river-decoration-v1-sync-next-commit role)))
          (list (list *commit* surface))))

(defun render-record (&rest entry-lists)
  "A record of one render sequence that creates the decoration :ROLE on
:SURFACE, then sends ENTRY-LISTS' entries, then render-finish."
  (append (list (list :render-start :manager)
                (list 'rwm:river-window-v1-get-decoration-above :window :role :surface))
          (apply #'append entry-lists)
          (list (list 'rwm:river-window-manager-v1-render-finish :manager))))

(test chrome-ordering-checks-reject-the-control-candidates
  (let ((drawn (emit-entries :role :surface :buffer))
        (unmapped (emit-entries :role :surface nil))
        (dirty (list (list 'rwm:river-window-manager-v1-manage-dirty :manager))))
    (is (null (sync-commit-problems (render-record drawn unmapped))))
    (is (null (null-attach-problems (render-record drawn unmapped) '(:surface))))
    (is (null (sync-commit-problems (render-record (subseq drawn 0 3) dirty (last drawn))))
        "a manage_dirty from another thread is not between the WM thread's requests")
    (is (sync-commit-problems (render-record))
        "a record without chrome passes the ordering check")
    (is (sync-commit-problems (render-record (emit-entries :role :surface :buffer :sync nil)))
        "an emit with no sync passes the ordering check")
    (is (sync-commit-problems (render-record unmapped (butlast drawn)))
        "a sync left without its commit passes the ordering check")
    (is (null-attach-problems
         (render-record drawn (emit-entries :role :surface nil :attach nil)) '(:surface))
        "an unmapping emit with no attach passes the null-attach check")
    (is (null-attach-problems (render-record drawn) '())
        "a record without a null attach passes the null-attach check")))

(defun removal-record (&key (destroy-bracket 2) (role-destroy t))
  "A record of a tab bar's removal: render 1 creates the shell surface :BAR-ROLE
on :BAR-SURFACE and unmaps it by a null attach; the surface is destroyed in render
DESTROY-BRACKET (1 or 2), its role first unless ROLE-DESTROY is nil; nil
DESTROY-BRACKET sends no destroy."
  (flet ((destroys ()
           (append (when role-destroy
                     (list (list 'rwm:river-shell-surface-v1-destroy :bar-role)))
                   (list (list *surface-destroy* :bar-surface)))))
    (append (list (list :render-start :manager)
                  (list 'rwm:river-window-manager-v1-get-shell-surface
                        :manager :bar-role :bar-surface)
                  (list *attach* :bar-surface nil 0 0)
                  (list 'rwm:river-shell-surface-v1-sync-next-commit :bar-role)
                  (list *commit* :bar-surface))
            (when (eql destroy-bracket 1) (destroys))
            (list (list 'rwm:river-window-manager-v1-render-finish :manager)
                  (list :render-start :manager))
            (when (eql destroy-bracket 2) (destroys))
            (list (list 'rwm:river-window-manager-v1-render-finish :manager)))))

(defun reap-record (&key (strips 2) (late nil) (destroy-surfaces t))
  "A record in which window :WINDOW gets STRIPS decorations, each destroyed
role then surface and then the window; LATE destroys the last strip after the
window; DESTROY-SURFACES nil leaves out the surface destroys."
  (let* ((names (loop for i below strips
                      collect (list (intern (format nil "ROLE-~D" i) :keyword)
                                    (intern (format nil "SURFACE-~D" i) :keyword))))
         (destroys (loop for (role surface) in names
                         collect (list (list 'rwm:river-decoration-v1-destroy role)
                                       (when destroy-surfaces
                                         (list *surface-destroy* surface)))))
         (window-destroy (list 'rwm:river-window-v1-destroy :window)))
    (remove nil
            (append (loop for (role surface) in names
                          collect (list 'rwm:river-window-v1-get-decoration-above
                                        :window role surface))
                    (apply #'append (if late (butlast destroys) destroys))
                    (list window-destroy)
                    (when late (car (last destroys)))))))

(test destruction-order-checks-reject-the-control-candidates
  (is (null (two-step-removal-problems (removal-record) :bar-surface)))
  (is (two-step-removal-problems (removal-record :destroy-bracket 1) :bar-surface)
      "a destroy in the null attach's bracket passes")
  (is (two-step-removal-problems (removal-record :destroy-bracket nil) :bar-surface)
      "a removal with no destroy passes")
  (is (two-step-removal-problems (removal-record :role-destroy nil) :bar-surface)
      "a removal with no role destroy passes")
  (is (null (reap-destroy-problems :window (reap-record))))
  (is (reap-destroy-problems :window (reap-record :late t))
      "a strip destroyed after the window passes")
  (is (reap-destroy-problems :window (reap-record :destroy-surfaces nil))
      "a strip whose surface is never destroyed passes"))

;;; The headless test.

(defun chrome-test-style ()
  "The test's own style: gaps, one reserved ring, and tab bars with distinct
colours for focused, active and inactive tabs and the pinned font, so a tab
switch redraws a bar."
  (test-style :inner-gap 8
              :rings '((2 #xFF0000FF #x00FF00FF))
              :bar-height 20
              :tab-focused '(#x0000FFFF #xFFFFFFFF)
              :tab-active '(#x404040FF #xFFFFFFFF)
              :tab-inactive '(#x202020FF #x808080FF)
              :font-family *test-font*
              :font-size 12))

(defun ring-keys (windows)
  "The keys of the ring strips of WINDOWS: per window its :top, :bottom, :left
and :right strip."
  (loop for window in windows
        append (loop for edge in '(:top :bottom :left :right)
                     collect (list :ring window edge))))

(defun named-keys (keys leaves)
  "KEYS with each window LEAVES names replaced by its name, for messages."
  (sublis (loop for (name . window) in leaves collect (cons window name)) keys))

(defun desired-chrome-keys ()
  "The keys the model desires for the stored plan, read on the WM thread: a
fixture check that the literal's keys are the model's, not the evidence."
  (in-wm (mapcar #'chrome-item-key
                 (desired-chrome (current-plan)
                                 (lambda (window)
                                   (values (window-width window) (window-height window)))
                                 #'window-label
                                 (seat-focus (current-seat))))))

(defun live-chrome-keys ()
  "The keys of the live chrome table, read on the WM thread."
  (in-wm (loop for key being the hash-keys of (wm-chrome *wm*) collect key)))

(defun live-chrome (key reader)
  "READER called on the WM thread on the live chrome-surface of KEY, or nil
when the live table has none."
  (in-wm (let ((chrome-surface (gethash key (wm-chrome *wm*))))
           (and chrome-surface (funcall reader chrome-surface)))))

(defun bar-buffer-proxy (n)
  "The wl_buffer proxy the live tab bar (:bar N) shows, or nil."
  (live-chrome (list :bar n)
               (lambda (chrome-surface)
                 (let ((buffer (chrome-surface-buffer chrome-surface)))
                   (and buffer (buffer-proxy buffer))))))

(defun check-live-keys (expected leaves)
  "Check that the live chrome table holds exactly the keys EXPECTED."
  (let ((live (live-chrome-keys)))
    (is (null (set-exclusive-or expected live :test #'equal))
        "the live table lacks ~S and has besides ~S"
        (named-keys (set-difference expected live :test #'equal) leaves)
        (named-keys (set-difference live expected :test #'equal) leaves))))

(test chrome-reaches-river
  "Chrome on a real connection: a tabbed container holding a window and a
nested container, under the test's style. After the first render the live
table holds each window's four ring strips and one bar; a tab switch redraws
the bar and river releases its replaced buffer; an edit removing the tabbed
container unmaps the bar; a closed window's chrome goes with it and nothing is
sent to it after the reap. Over the whole record, every chrome commit in a
render sequence is synced and every unmapping emit is a null attach."
  (with-saved-style
    (setf *style* (chrome-test-style))
    (with-session ()
      (with-observer
        (with-release-observer
          ;; Every interface whose requests the WM thread could send between
          ;; an emit's requests, so "straight after" means what it says.
          (with-request-observer (com.andrewsoutar.cl-wayland-client:wl-surface
                                  com.andrewsoutar.cl-wayland-client:wl-buffer
                                  com.andrewsoutar.cl-wayland-client:wl-shm-pool
                                  com.andrewsoutar.cl-wayland-client:wl-shm
                                  com.andrewsoutar.cl-wayland-client:wl-compositor
                                  com.andrewsoutar.cl-wayland-client:wl-region
                                  rwm:river-window-manager-v1 rwm:river-window-v1
                                  rwm:river-decoration-v1 rwm:river-shell-surface-v1
                                  rwm:river-node-v1 rwm:river-seat-v1 rwm:river-output-v1)
            (spawn-windows 4)
            (await-plan-sizes)
            (let* ((leaves (in-wm (mapcar #'cons '(a b c d) (tree-windows (current-tree)))))
                   (windows (mapcar #'cdr leaves))
                   (a (leaf 'a leaves)))
              (in-wm-settled
                (install-tree '(share-h () a (tabbed () b (share-v () c d))) leaves)
                (focus-window (current-seat) (leaf 'b leaves)))
              ;; Step 1. Every window has area, hidden tabs too, so each has
              ;; four strips; the tabbed container is the only one with a bar.
              (let ((expected (append (ring-keys windows) (list (list :bar 0)))))
                (is (null (set-exclusive-or expected (desired-chrome-keys) :test #'equal))
                    "fixture: the model desires other keys than the literal's")
                (check-live-keys expected leaves))
              ;; Step 2. Focusing c makes the nested container the active tab,
              ;; which redraws the bar.
              (let ((old (bar-buffer-proxy 0)))
                (is-true old "the bar shows no buffer")
                (in-wm-settled (focus-window (current-seat) (leaf 'c leaves)))
                (let ((new (bar-buffer-proxy 0)))
                  (is (and new (not (eq new old))) "the tab switch left the bar's buffer ~S" new))
                (is-true (and old (await-release-of old))
                         "river never released the bar's replaced buffer"))
              ;; A tree edit that removes the tabbed container, so its bar is
              ;; destroyed: unmapped by a null attach.
              (let ((bar-surface (live-chrome (list :bar 0) #'chrome-surface-surface)))
                (is-true bar-surface "the bar has no surface")
                (in-wm-settled (install-tree '(share-h () a b (share-v () c d)) leaves))
                (check-live-keys (ring-keys windows) leaves)
                ;; Close a and wait for the reap; settle, so a render follows.
                (in-wm (request-close a))
                (is-eventually (in-wm (not (member a (wm-windows *wm*)))) "a was never reaped")
                (in-wm-settled nil)
                (check-live-keys (ring-keys (remove a windows)) leaves)
                (let ((entries (observed-requests)))
                  (check-nothing-sent-after-reap (window-proxy a) entries)
                  (check-destruction-order (window-proxy a) bar-surface entries)
                  (check-syncs-pair-with-commits entries)
                  (check-null-attaches entries (list bar-surface))))
              (is-true (wm-alive-p) "river ended the session"))))))))
