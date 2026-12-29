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
    rwm:river-window-v1-get-decoration-below
    rwm:river-window-manager-v1-get-shell-surface)
  "The requests that give a wl_surface a chrome role, each recorded as (REQUEST
PROXY ROLE SURFACE): a ring strip's decoration above its window, a shadow
strip's below it, a tab bar's shell surface.")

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

(defun live-strip-objects (window)
  "The (role . wl_surface) of each live ring strip of WINDOW, read on the WM
thread in edge order. A ring is screen chrome (DEC-242), so it is not among the
window's decorations: the live table is where its key names its window."
  (loop for edge in '(:top :bottom :left :right)
        for pair = (read-live-chrome (list :ring window edge)
                                     (lambda (chrome-surface)
                                       (cons (chrome-surface-role chrome-surface)
                                             (chrome-surface-surface chrome-surface))))
        when pair collect pair))

(defun check-nothing-sent-after-reap (window-proxy strips entries)
  "Check that ENTRIES, which reap the window WINDOW-PROXY, hold a render
sequence after the reap and send no request on the roles or wl_surfaces of
STRIPS, its ring strips, after it."
  (let* ((objects (loop for (role . surface) in strips append (list role surface)))
         (reap (find-if (lambda (entry)
                          (request-on-p entry 'rwm:river-window-v1-destroy window-proxy))
                        entries :from-end t))
         (after (rest (member reap entries :test #'eq)))
         (late (remove-if-not (lambda (entry) (member (second entry) objects)) after)))
    (is (<= 8 (length objects))
        "the closed window's strips gave ~D objects, not 4 surfaces and 4 roles"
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

(defun entry-index (entry entries)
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
               (> (entry-index role-destroy entries) (entry-index destroy entries)))
      (push "the wl_surface was destroyed before its role" problems))
    (nreverse problems)))

(defun reap-destroy-problems (window-proxy strips entries)
  "What breaks the reap's order in the request record ENTRIES for the window
WINDOW-PROXY: each strip of STRIPS has its node, role and wl_surface destroyed,
in that order, before the window's last river_window_v1.destroy."
  (let* ((entries (wm-thread-requests entries))
         (reap (find-if (lambda (entry)
                          (request-on-p entry 'rwm:river-window-v1-destroy window-proxy))
                        entries :from-end t))
         (problems '()))
    (unless reap (push "the window was never destroyed" problems))
    (dolist (strip strips)
      (let ((surface (cdr strip)))
        (multiple-value-bind (strip-problems destroy)
            (destroy-problems (surface-objects surface entries) entries)
          (setf problems (append strip-problems problems))
          (when (and reap destroy
                     (> (entry-index destroy entries) (entry-index reap entries)))
            (push (format nil "strip ~S: destroyed after the window" surface)
                  problems)))))
    (nreverse problems)))

(defun check-destruction-order (window-proxy strips bar-surface entries)
  "Check the two-step removal of BAR-SURFACE and the reap of WINDOW-PROXY's
strips, STRIPS, over ENTRIES."
  (check-no-problems (two-step-removal-problems entries bar-surface) "two-step removal")
  (check-no-problems (reap-destroy-problems window-proxy strips entries) "reap destroy order"))

;;; Cleanup after a failed chrome operation (design § Applying operations,
;;; Failure; RV-017 F-2's teardown witness). The fault kit below marks the
;;; record where it made an operation fail, with an entry
;;;
;;;   (:FAULT NAME POINT OPERATION KEY SURFACE)
;;;
;;; NAME the fault's, POINT where it fired (:paint inside prepare-buffer after
;;; the wl_buffer exists, :attach after an attach inside emit-buffer, :record
;;; instead of record-chrome, after the commit), OPERATION :create or :draw,
;;; KEY the item's, SURFACE the wl_surface the operation drew on (nil for a
;;; create that had made none). The witness reads everything else from the
;;; requests the constructors were sent with, not from the live table: the
;;; new wl_buffer is the last one created before the mark.

(defparameter *create-buffer* 'com.andrewsoutar.cl-wayland-client:wl-shm-pool-create-buffer)

(defparameter *create-surface* 'com.andrewsoutar.cl-wayland-client:wl-compositor-create-surface)

(defparameter *buffer-destroy* 'com.andrewsoutar.cl-wayland-client:wl-buffer-destroy)

(defparameter *pool-destroy* 'com.andrewsoutar.cl-wayland-client:wl-shm-pool-destroy)

(defparameter *role-destroys*
  '((rwm:river-window-v1-get-decoration-above . rwm:river-decoration-v1-destroy)
    (rwm:river-window-v1-get-decoration-below . rwm:river-decoration-v1-destroy)
    (rwm:river-window-manager-v1-get-shell-surface . rwm:river-shell-surface-v1-destroy))
  "Each chrome role's constructor, and the request that destroys the role.")

(defun fault-mark (name entries)
  "The mark of the fault NAME in ENTRIES, or nil."
  (find-if (lambda (entry) (and (eq :fault (first entry)) (eq name (second entry)))) entries))

(defun removes-surface-p (point operation)
  "True when the cleanup of an operation failing at POINT unmaps its surface
and destroys it a render later: a draw's, and any after the commit."
  (or (eq operation :draw) (eq point :record)))

(defun removed-surfaces (entries)
  "The wl_surfaces of the faults marked in ENTRIES whose cleanup unmaps them."
  (loop for (kind nil point operation nil surface) in entries
        when (and (eq kind :fault) surface (removes-surface-p point operation))
          collect surface))

(defun entries-before (entry entries)
  "The entries of ENTRIES before ENTRY, one of them."
  (ldiff entries (member entry entries :test #'eq)))

(defun attach-of-p (entry surface)
  "True when ENTRY records an attach on SURFACE."
  (and (eq *attach* (first entry)) (eq surface (second entry))))

(defun buffer-objects (made)
  "The destroys that free the wl_buffer the entry MADE created: the wl_buffer's,
then its pool's, each (REQUEST PROXY)."
  (list (list *buffer-destroy* (third made)) (list *pool-destroy* (second made))))

(defun surface-objects (surface entries)
  "The destroys that take down the chrome wl_surface SURFACE, in their order:
its node's, if it has one, its role's, then its own, each (REQUEST PROXY). The
role and node are the ones ENTRIES made for it."
  (let* ((made (find-if (lambda (entry)
                          (and (member (first entry) *chrome-role-requests*)
                               (eq surface (fourth entry))))
                        entries))
         (role (third made))
         (node (third (find-if (lambda (entry)
                                 (request-on-p entry 'rwm:river-shell-surface-v1-get-node role))
                               entries))))
    (append (when node (list (list 'rwm:river-node-v1-destroy node)))
            (when made (list (list (cdr (assoc (first made) *role-destroys*)) role)))
            (list (list *surface-destroy* surface)))))

(defun destroy-problems (objects entries &key in by after)
  "What breaks the destruction of OBJECTS, each (REQUEST PROXY), in ENTRIES:
each is sent exactly once, in the order of OBJECTS and after the entry AFTER
when given; in render bracket IN when given; no later than the end of render
bracket BY when given. Second value: the last of those entries sent, else
AFTER."
  (let ((close (and by (nth by (nth-value 1 (render-brackets entries)))))
        (previous after)
        (problems '()))
    (flet ((problem (control &rest arguments)
             (push (apply #'format nil control arguments) problems)))
      (loop for (request proxy) in objects
            for sent = (remove-if-not (lambda (entry) (request-on-p entry request proxy)) entries)
            do (if (/= 1 (length sent))
                   (problem "~S on ~S was sent ~D times, not once" request proxy (length sent))
                   (let* ((entry (first sent))
                          (position (entry-index entry entries))
                          (bracket (bracket-index entry entries)))
                     (when (and in (not (eql in bracket)))
                       (problem "~S on ~S is in render bracket ~S, not ~S" request proxy bracket in))
                     (when (and by (not (and close (< position (entry-index close entries)))))
                       (problem "~S on ~S comes after render bracket ~S" request proxy by))
                     (when (and previous (< position (entry-index previous entries)))
                       (problem "~S on ~S comes before ~S" request proxy previous))
                     (setf previous entry)))))
    (values (nreverse problems) previous)))

(defun removal-problems (surface mark bracket entries)
  "What breaks the removal of SURFACE after the fault MARK in render bracket
BRACKET: a null attach after MARK in that bracket, then its node, role and
surface destroyed in the next. Second value: the surface's destroy entry."
  (let ((attach (find-if (lambda (entry) (and (attach-of-p entry surface) (null (third entry))))
                         (member mark entries :test #'eq))))
    (multiple-value-bind (problems destroy)
        (destroy-problems (surface-objects surface entries) entries :in (1+ bracket) :after attach)
      (values (append (unless (and attach (eql bracket (bracket-index attach entries)))
                        (list (format nil "~S got no null attach in render bracket ~S after the fault"
                                      surface bracket)))
                      problems)
              destroy
              attach))))

(defun shown-before (surface new mark entries)
  "The entry that created the buffer SURFACE showed before the wl_buffer NEW:
the last buffer other than NEW attached to SURFACE before MARK, or nil."
  (let* ((before (entries-before mark entries))
         (old (third (find-if (lambda (entry)
                                (and (attach-of-p entry surface) (third entry)
                                     (not (eq new (third entry)))))
                              before :from-end t))))
    (and old (find-if (lambda (entry) (and (eq *create-buffer* (first entry)) (eq old (third entry))))
                      before))))

(defun failed-create-problems (surface new bracket entries)
  "What breaks the cleanup of a create that failed before the commit in render
bracket BRACKET of ENTRIES: SURFACE, when it made one, was created in that
bracket and its node, role and itself are destroyed in it; then NEW, the
destroys of its new wl_buffer and pool (BUFFER-OBJECTS), are sent in it."
  (if surface
      (multiple-value-bind (problems destroy)
          (destroy-problems (surface-objects surface entries) entries :in bracket)
        (append (unless (find-if (lambda (entry)
                                   (and (eq *create-surface* (first entry))
                                        (eq surface (third entry))
                                        (eql bracket (bracket-index entry entries))))
                                 entries)
                  (list (format nil "~S was not created in render bracket ~S" surface bracket)))
                problems
                (destroy-problems new entries :in bracket :after destroy)))
      (destroy-problems new entries :in bracket)))

(defun fault-cleanup-problems (name entries)
  "What breaks the cleanup of the operation the fault NAME made fail, in the
request record ENTRIES. The fault lies in a render bracket, after the new
wl_buffer was created in it. Before the commit: a create's node, role and
wl_surface are destroyed in that bracket, then the new wl_buffer and pool; a
draw's surface is removed (a null attach in that bracket, the destroys in the
next) and the new wl_buffer and pool are destroyed in that bracket, after the
null attach when the buffer was attached. After the commit: the surface is
removed, the new wl_buffer and pool destroyed after it. A draw's old buffer and
pool are destroyed by the end of the next bracket. Each destroy is sent once."
  (let* ((entries (wm-thread-requests entries))
         (mark (fault-mark name entries)))
    (unless mark
      (return-from fault-cleanup-problems (list (format nil "the fault ~S never fired" name))))
    (destructuring-bind (point operation key surface) (cddr mark)
      (let* ((bracket (bracket-index mark entries))
             (made (find *create-buffer* (entries-before mark entries) :key #'first :from-end t))
             (new (buffer-objects made)))
        (unless (and bracket made (eql bracket (bracket-index made entries)))
          (return-from fault-cleanup-problems
            (list (format nil "the fault ~S on ~S is in render bracket ~S, after no wl_buffer ~
                               created in it" name key bracket))))
        (flet ((old-buffer ()
                 (let ((old (shown-before surface (third made) mark entries)))
                   (if old
                       (destroy-problems (buffer-objects old) entries :by (1+ bracket))
                       (list (format nil "~S showed no buffer before the fault" surface))))))
          (cond ((not (removes-surface-p point operation))
                 ;; A create before the commit.
                 (failed-create-problems surface new bracket entries))
                ((not (eq point :record))
                 ;; A draw before the commit.
                 (multiple-value-bind (problems destroy attach)
                     (removal-problems surface mark bracket entries)
                   (declare (ignore destroy))
                   (append problems
                           (destroy-problems new entries :in bracket
                                                         :after (and (eq point :attach) attach))
                           (old-buffer))))
                (t
                 ;; After the commit.
                 (multiple-value-bind (problems destroy) (removal-problems surface mark bracket entries)
                   (append problems
                           (destroy-problems new entries :in (1+ bracket) :after destroy)
                           (when (eq operation :draw) (old-buffer)))))))))))

(defun check-fault-cleanup (name entries)
  "Check the cleanup of the fault NAME over ENTRIES (FAULT-CLEANUP-PROBLEMS)."
  (check-no-problems (fault-cleanup-problems name entries) (format nil "cleanup of ~S" name)))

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
  "A record in which window :WINDOW gets STRIPS strips, each destroyed role
then surface and then the window; LATE destroys the last strip after the
window; DESTROY-SURFACES nil leaves out the surface destroys. Second value: the
strips as (role . wl_surface) pairs."
  (let* ((names (loop for i below strips
                      collect (list (intern (format nil "ROLE-~D" i) :keyword)
                                    (intern (format nil "SURFACE-~D" i) :keyword))))
         (destroys (loop for (role surface) in names
                         collect (list (list 'rwm:river-decoration-v1-destroy role)
                                       (when destroy-surfaces
                                         (list *surface-destroy* surface)))))
         (window-destroy (list 'rwm:river-window-v1-destroy :window)))
    (values (remove nil
                    (append (loop for (role surface) in names
                                  collect (list 'rwm:river-window-v1-get-decoration-above
                                                :window role surface))
                            (apply #'append (if late (butlast destroys) destroys))
                            (list window-destroy)
                            (when late (car (last destroys)))))
            (loop for (role surface) in names collect (cons role surface)))))

(test destruction-order-checks-reject-the-control-candidates
  (is (null (two-step-removal-problems (removal-record) :bar-surface)))
  (is (two-step-removal-problems (removal-record :destroy-bracket 1) :bar-surface)
      "a destroy in the null attach's bracket passes")
  (is (two-step-removal-problems (removal-record :destroy-bracket nil) :bar-surface)
      "a removal with no destroy passes")
  (is (two-step-removal-problems (removal-record :role-destroy nil) :bar-surface)
      "a removal with no role destroy passes")
  (multiple-value-bind (record strips) (reap-record)
    (is (null (reap-destroy-problems :window strips record))))
  (multiple-value-bind (record strips) (reap-record :late t)
    (is (reap-destroy-problems :window strips record)
        "a strip destroyed after the window passes"))
  (multiple-value-bind (record strips) (reap-record :destroy-surfaces nil)
    (is (reap-destroy-problems :window strips record)
        "a strip whose surface is never destroyed passes")))

(defun bracketed (&rest renders)
  "A record of RENDERS, each a list of entries, each between a render-start
and a render-finish mark."
  (loop for render in renders
        append (append (list (list :render-start :manager))
                       render
                       (list (list 'rwm:river-window-manager-v1-render-finish :manager)))))

(defun repeated (count entry)
  "A list of COUNT copies of ENTRY."
  (loop repeat count collect entry))

(defun failed-create-record (&key (cleanup-render 0) (surface-destroy t) (buffer-destroys 1))
  "A record of a tab bar's create whose attach fails in render 0: the fault :F
is marked after the new wl_buffer :W (pool :POOL) is attached to the new
wl_surface :S, whose shell surface :ROLE has the node :NODE. Render
CLEANUP-RENDER (0 or 1) destroys the node, the role and the wl_surface (none
with SURFACE-DESTROY nil: a leak), then :W BUFFER-DESTROYS times, then :POOL."
  (let ((cleanup (append (list (list 'rwm:river-node-v1-destroy :node)
                               (list 'rwm:river-shell-surface-v1-destroy :role))
                         (when surface-destroy (list (list *surface-destroy* :s)))
                         (repeated buffer-destroys (list *buffer-destroy* :w))
                         (list (list *pool-destroy* :pool)))))
    (bracketed (append (list (list *create-buffer* :pool :w 0 4 4 16 :argb8888)
                             (list *create-surface* :compositor :s)
                             (list 'rwm:river-window-manager-v1-get-shell-surface :manager :role :s)
                             (list 'rwm:river-shell-surface-v1-get-node :role :node)
                             (list *attach* :s :w 0 0)
                             (list :fault :f :attach :create '(:bar 0) :s))
                       (when (eql cleanup-render 0) cleanup))
               (when (eql cleanup-render 1) cleanup))))

(defun failed-redraw-record (&key (point :record) (cleanup-render 2) (buffer-destroys 1)
                                  (old-destroys 1) free-before-unmap)
  "A record in which render 0 shows the wl_buffer :OLD (pool :OLD-POOL) on the
ring strip :S (decoration :ROLE) and render 1 redraws it with :W (pool :POOL),
failing at POINT. :attach marks the fault :F after the attach of :W, then
unmaps :S by a null attach and destroys :W and :POOL (in the other order with
FREE-BEFORE-UNMAP true: freed while attached). :record marks it after the
commit, then unmaps :S. Render CLEANUP-RENDER (1 or 2) destroys the role and
:S, then (for :record) :W BUFFER-DESTROYS times and :POOL, then :OLD
OLD-DESTROYS times and :OLD-POOL."
  (let* ((key '(:ring :window :top))
         (sync (list 'rwm:river-decoration-v1-sync-next-commit :role))
         (commit (list *commit* :s))
         (unmap (list (list *attach* :s nil 0 0) sync commit))
         (frees (append (repeated buffer-destroys (list *buffer-destroy* :w))
                        (list (list *pool-destroy* :pool))))
         (cleanup (append (list (list 'rwm:river-decoration-v1-destroy :role)
                                (list *surface-destroy* :s))
                          (when (eq point :record) frees)
                          (repeated old-destroys (list *buffer-destroy* :old))
                          (list (list *pool-destroy* :old-pool))))
         (redraw (append (list (list *create-buffer* :pool :w 0 4 4 16 :argb8888)
                               (list 'rwm:river-decoration-v1-set-offset :role 0 0)
                               (list *attach* :s :w 0 0))
                         (ecase point
                           (:attach (append (list (list :fault :f :attach :draw key :s))
                                            (if free-before-unmap
                                                (append frees unmap)
                                                (append unmap frees))))
                           (:record (append (list (list 'com.andrewsoutar.cl-wayland-client:wl-surface-damage
                                                        :s 0 0 4 4)
                                                  sync commit
                                                  (list :fault :f :record :draw key :s))
                                            unmap))))))
    (bracketed (list (list *create-buffer* :old-pool :old 0 4 4 16 :argb8888)
                     (list *create-surface* :compositor :s)
                     (list 'rwm:river-window-v1-get-decoration-above :window :role :s)
                     (list *attach* :s :old 0 0)
                     sync commit)
               (append redraw (when (eql cleanup-render 1) cleanup))
               (when (eql cleanup-render 2) cleanup))))

(test fault-cleanup-checks-reject-the-control-candidates
  (is (null (fault-cleanup-problems :f (failed-create-record))))
  (is (fault-cleanup-problems :f (failed-create-record :surface-destroy nil))
      "a create that leaks its surface passes")
  (is (fault-cleanup-problems :f (failed-create-record :buffer-destroys 0))
      "a buffer never destroyed passes")
  (is (fault-cleanup-problems :f (failed-create-record :buffer-destroys 2))
      "a buffer destroyed twice passes")
  (is (fault-cleanup-problems :f (failed-create-record :cleanup-render 1))
      "a create cleaned up a render late passes")
  (is (null (fault-cleanup-problems :f (failed-redraw-record))))
  (is (null (fault-cleanup-problems :f (failed-redraw-record :point :attach))))
  (is (fault-cleanup-problems :f (failed-redraw-record :cleanup-render 1))
      "a surface destroyed in its null attach's render passes")
  (is (fault-cleanup-problems :f (failed-redraw-record :buffer-destroys 0))
      "a new buffer never destroyed passes")
  (is (fault-cleanup-problems :f (failed-redraw-record :old-destroys 0))
      "an old buffer never destroyed passes")
  (is (fault-cleanup-problems :f (failed-redraw-record :old-destroys 2))
      "an old buffer destroyed twice passes")
  (is (fault-cleanup-problems :f (failed-redraw-record :point :attach :free-before-unmap t))
      "a buffer freed while its attach was pending passes")
  (is (fault-cleanup-problems :f (bracketed '()))
      "a record without the fault passes")
  (is (equal '(:s) (removed-surfaces (failed-redraw-record))))
  (is (null (removed-surfaces (failed-create-record)))))

;;; The headless test.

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
  (in-wm (mapcar #'chrome-item-key (desired-chrome-of *wm*))))

(defun live-chrome-keys ()
  "The keys of the live chrome table, read on the WM thread."
  (in-wm (loop for key being the hash-keys of (wm-chrome *wm*) collect key)))

(defun read-live-chrome (key reader)
  "READER called on the WM thread on the live chrome-surface of KEY, or nil
when the live table has none."
  (in-wm (let ((chrome-surface (gethash key (wm-chrome *wm*))))
           (and chrome-surface (funcall reader chrome-surface)))))

(defun root-container-ids ()
  "The ids of the containers that are children of the current tree's root, in
order, read on the WM thread. A headless session's WM mints random ids, so a
test reads them here and writes none as a literal."
  (loop for child in (container-children (current-tree))
        for item = (child-item child)
        when (container-p item) collect (container-id item)))

(defun live-bar-surface (id)
  "The wl_surface of the live tab bar (:bar ID), or nil."
  (read-live-chrome (list :bar id) #'chrome-surface-surface))

(defun bar-buffer-proxy (id)
  "The wl_buffer proxy the live tab bar (:bar ID) shows, or nil."
  (read-live-chrome (list :bar id)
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

(defparameter *spawn-rule* 'share-h
  "The default rule the chrome sessions supply while they spawn: the four windows
arrive in one share-h container, so each is tiled and reports its size before the
test installs the tree it means to read. Supplied, not read: the shipped default
is config (STD-001).")

(defmacro with-spawn-rule (&body body)
  "Run BODY with *DEFAULT-RULE* supplied by *SPAWN-RULE* for the window spawn:
every chrome test that spawns without installing a tree first takes its spawn
shape from here, not from the shipped default (STD-001)."
  `(with-saved-values (orrery.wm:*default-rule*)
     (setf orrery.wm:*default-rule* *spawn-rule*)
     ,@body))

(defun call-with-chrome-session (function)
  "Call FUNCTION with LEAVES, the alist naming the windows a to d, in a fresh
session under the test's style and *SPAWN-RULE*, with the observers installed
(sizes, releases, and the requests of every interface the WM thread could send
between an emit's requests, so \"straight after\" means what it says), once
the four windows have their planned sizes and the tree is a tabbed container
holding b and a nested container of c and d, beside a, with b focused."
  (with-spawn-rule
    (with-session (nil (chrome-test-style))
      (with-observer
        (with-release-observer
          (call-with-request-observer
           *render-side-interfaces*
           (lambda ()
             (spawn-windows 4)
             (await-plan-sizes)
             (let ((leaves (in-wm (mapcar #'cons '(a b c d)
                                          (tree-windows (current-tree))))))
               (in-wm-settled
                 (install-tree '(share-h () a (tabbed () b (share-v () c d)))
                               leaves)
                 (setf (seat-focus (current-seat) (presented-cell))
                       (leaf 'b leaves)))
               (funcall function leaves)))))))))

(defmacro with-chrome-session ((leaves) &body body)
  "Run BODY with LEAVES bound as CALL-WITH-CHROME-SESSION describes."
  `(call-with-chrome-session (lambda (,leaves) ,@body)))

(defun focus-leaf (name leaves)
  "Focus the window LEAVES names NAME; return once the WM is idle."
  (in-wm-settled (setf (seat-focus (current-seat) (presented-cell))
                       (leaf name leaves))))

(test chrome-reaches-river
  "Chrome on a real connection: a tabbed container holding a window and a
nested container, under the test's style. After the first render the live
table holds four ring strips for each shown window and one bar; a tab switch
redraws the bar, moves the rings to the newly shown windows, and river releases
the replaced buffer; an edit removing the tabbed container unmaps the bar; a
closed window's ring strips go with it, role, node and surface, and nothing is
sent to them after the reap. Over the whole record, every chrome commit in a
render sequence is synced and every unmapping emit is a null attach."
  (with-chrome-session (leaves)
    (let* ((windows (mapcar #'cdr leaves))
           (a (leaf 'a leaves))
           (b (leaf 'b leaves))
           (c (leaf 'c leaves))
           (d (leaf 'd leaves))
           (bar (first (root-container-ids))))
      ;; Step 1. The picture shows the root's a and the tabbed container's
      ;; active tab b, so only they have rings, four strips each (a placement
      ;; the picture does not show has none, RV-113 F-1); the tabbed container
      ;; is the only one with a bar.
      (let ((expected (append (ring-keys (list a b)) (list (list :bar bar)))))
        (is (null (set-exclusive-or expected (desired-chrome-keys) :test #'equal))
            "fixture: the model desires other keys than the literal's")
        (check-live-keys expected leaves))
      ;; Step 2. Focusing c makes the nested container the active tab,
      ;; which redraws the bar and shows c and d in place of b.
      (let ((old (bar-buffer-proxy bar)))
        (is-true old "the bar shows no buffer")
        (focus-leaf 'c leaves)
        (let ((new (bar-buffer-proxy bar)))
          (is (and new (not (eq new old))) "the tab switch left the bar's buffer ~S" new))
        (is-true (and old (await-release-of old))
                 "river never released the bar's replaced buffer")
        (check-live-keys (append (ring-keys (list a c d)) (list (list :bar bar)))
                         leaves))
      ;; A tree edit that removes the tabbed container, so its bar is
      ;; destroyed: unmapped by a null attach.
      (let ((bar-surface (live-bar-surface bar)))
        (is-true bar-surface "the bar has no surface")
        (in-wm-settled (install-tree '(share-h () a b (share-v () c d)) leaves))
        (check-live-keys (ring-keys windows) leaves)
        ;; Close a and wait for the reap; settle, so a render follows. Its
        ;; four ring strips are read while it lives: they are screen chrome, so
        ;; the record alone does not say whose they are.
        (let ((strips (live-strip-objects a)))
          (is (= 4 (length strips)) "a did not have four live ring strips")
          (in-wm (request-close a))
          (is-eventually (in-wm (not (member a (wm-windows *wm*)))) "a was never reaped")
          (in-wm-settled nil)
          (check-live-keys (ring-keys (remove a windows)) leaves)
          (let ((entries (observed-requests)))
            (check-nothing-sent-after-reap (window-proxy a) strips entries)
            (check-destruction-order (window-proxy a) strips bar-surface entries)
            (check-syncs-pair-with-commits entries)
            (check-null-attaches entries (list bar-surface)))))
      (is-true (wm-alive-p) "river ended the session"))))

;;; The selection outline (SL-008 PHASE-04): four screen-origin strips, each a
;;; shell surface with a node and an empty input region, raised above the bars.

(defparameter *set-input-region*
  'com.andrewsoutar.cl-wayland-client:wl-surface-set-input-region)

(defparameter *region-add* 'com.andrewsoutar.cl-wayland-client:wl-region-add)

(defun selection-keys ()
  "The keys of the four selection outline strips."
  (loop for edge in '(:top :bottom :left :right) collect (list :selection 0 edge)))

(defun shell-surface-given-p (surface entries)
  "True when ENTRIES give the wl_surface SURFACE a shell surface (get_shell_surface)."
  (find-if (lambda (entry)
             (and (eq 'rwm:river-window-manager-v1-get-shell-surface (first entry))
                  (eq surface (fourth entry))))
           entries))

(defun input-region-problems (surface box entries)
  "What breaks SURFACE's input region in the request record ENTRIES: its last
set_input_region names a region whose wl_region.add calls are exactly the one
box BOX, (x y width height), or none when BOX is nil. A surface set twice is
judged by what it carries last, as a strip that changes shape is."
  (let ((sets (remove-if-not (lambda (entry)
                               (request-on-p entry *set-input-region* surface))
                             entries)))
    (if (null sets)
        (list (format nil "~S got no set_input_region request" surface))
        (let* ((region (third (first (last sets))))
               (adds (remove-if-not (lambda (entry) (request-on-p entry *region-add* region))
                                    entries))
               (rects (mapcar (lambda (entry) (subseq entry 2)) adds)))
          (unless (equal (if box (list box) '()) rects)
            (list (format nil "the input region of ~S is ~S, not ~S"
                          surface rects (or box '()))))))))

(defun place-top-problems (bar-node strip-nodes entries)
  "What breaks the raise order in the request record ENTRIES: each of STRIP-NODES
got a place_top, and its last lies after BAR-NODE's last, in the same render
bracket (the last render raised the bar, then the strips)."
  (flet ((place-tops (node)
           (remove-if-not (lambda (entry)
                            (request-on-p entry 'rwm:river-node-v1-place-top node))
                          entries)))
    (let ((bar (first (last (place-tops bar-node))))
          (problems '()))
      (unless bar (push "the bar got no place_top" problems))
      (dolist (node strip-nodes)
        (let ((strip (first (last (place-tops node)))))
          (cond ((null strip) (push (format nil "~S got no place_top" node) problems))
                ((null bar))
                ((not (and (< (entry-index bar entries) (entry-index strip entries))
                           (eql (bracket-index bar entries) (bracket-index strip entries))))
                 (push (format nil "the place_top of ~S does not follow the bar's in its render"
                               node)
                       problems)))))
      (nreverse problems))))

(test selection-outline-reaches-river
  "Steps 1 and 2 of the selection outline's headless check (SL-008 PHASE-04
EX-4). With b focused, select-parent selects the tabbed container: the live
table gains the four (:selection index edge) keys, each strip has a shell surface and
an empty input region, and its place_top follows the bar's in the render's
request record. Focusing c drops the selection: the keys leave the live table
and each strip is unmapped by a null attach; the rings follow the picture,
from a and b to a, c and d."
  (with-chrome-session (leaves)
    (let* ((a (leaf 'a leaves))
           (b (leaf 'b leaves))
           (c (leaf 'c leaves))
           (d (leaf 'd leaves))
           (bar (first (root-container-ids)))
           (base (append (ring-keys (list a b)) (list (list :bar bar))))
           (with-outline (append base (selection-keys)))
           (after-focus-c (append (ring-keys (list a c d))
                                  (list (list :bar bar)))))
      (check-live-keys base leaves)
      (in-wm-settled (let ((*seat* (current-seat))) (select-parent)))
      (is (null (set-exclusive-or with-outline (desired-chrome-keys) :test #'equal))
          "fixture: the model desires other keys than the literal's")
      (check-live-keys with-outline leaves)
      (let* ((strips (loop for key in (selection-keys)
                           collect (read-live-chrome key #'chrome-surface-surface)))
             (strip-nodes (loop for key in (selection-keys)
                                collect (read-live-chrome key #'chrome-surface-node)))
             (bar-node (read-live-chrome (list :bar bar) #'chrome-surface-node))
             (entries (observed-requests)))
        (is (every #'identity strips) "a selection strip has no surface")
        (is (and bar-node (every #'identity strip-nodes)) "a strip or the bar has no node")
        (dolist (surface (remove nil strips))
          (is-true (shell-surface-given-p surface entries)
                   "~S was given no shell surface" surface)
          (check-no-problems (input-region-problems surface nil entries)
                             "empty input region"))
        (check-no-problems (place-top-problems bar-node strip-nodes entries) "raise order")
        (focus-leaf 'c leaves)
        (check-live-keys after-focus-c leaves)
        (check-null-attaches (observed-requests) (remove nil strips)))
      (is-true (wm-alive-p) "river ended the session"))))

;;; A float's shadow (SL-016 PHASE-08, design § The shadow): strips below the
;;; window, decorations made by get_decoration_below, each committed with a
;;; buffer, and unmapped by a null attach when the window is tiled again. The
;;; session's style is the test's own: a shadow and no ring.

(defun below-decorations (window-proxy entries)
  "The (REQUEST PROXY ROLE SURFACE) entries of ENTRIES that make a decoration
below the window WINDOW-PROXY."
  (remove-if-not (lambda (entry)
                   (request-on-p entry 'rwm:river-window-v1-get-decoration-below
                                 window-proxy))
                 entries))

(defun buffer-commit-problems (surface entries)
  "What breaks the first picture of SURFACE in ENTRIES: a wl_surface.attach of a
buffer (not null), and after it a wl_surface.commit on SURFACE."
  (let* ((attach (find-if (lambda (entry) (and (attach-of-p entry surface) (third entry)))
                          entries))
         (commit (and attach
                      (find-if (lambda (entry) (request-on-p entry *commit* surface))
                               (rest (member attach entries :test #'eq))))))
    (cond ((null attach) (list (format nil "~S got no attach of a buffer" surface)))
          ((null commit) (list (format nil "~S was not committed after its attach" surface))))))

(test a-floated-window-gets-shadow-decorations-below-it-with-a-buffer-and-loses-them-when-tiled
  (with-session (nil (test-style :float-shadow (list '(12) #x000000c0)))
    (with-observer
      (call-with-request-observer
       *render-side-interfaces*
       (lambda ()
         (spawn-windows 1)
         (await-plan-sizes)
         (let ((window (in-wm (first (tree-windows (current-tree))))))
           (in-wm-settled (setf (seat-focus (current-seat) (presented-cell)) window))
           (in-wm-settled (toggle-floating))
           (await-plan-sizes)
           (let* ((below (below-decorations (window-proxy window) (observed-requests)))
                  (entries (observed-requests)))
             (is (= 2 (length below)) "the float's below decorations: ~S" below)
             (is (null (set-exclusive-or
                        (list (shadow-key window 0 :right) (shadow-key window 0 :bottom))
                        (remove-if-not (lambda (key) (eq :shadow (chrome-key-kind key)))
                                       (live-chrome-keys))
                        :test #'equal))
                 "the live shadow keys")
             (loop for (nil nil nil surface) in below
                   do (check-no-problems (buffer-commit-problems surface entries)
                                         "shadow buffer and commit"))
             (check-syncs-pair-with-commits entries)
             (in-wm-settled (toggle-floating))
             (await-plan-sizes)
             (is (notany (lambda (key) (eq :shadow (chrome-key-kind key))) (live-chrome-keys))
                 "the shadow outlived tiling the window again")
             (check-null-attaches (observed-requests)
                                  (loop for (nil nil nil surface) in below collect surface)))
           (is-true (in-wm t) "the WM did not answer after the shadow")
           (is-true (wm-alive-p) "river ended the session")))))))

;;; The fault kit (PHASE-12 D8): it makes one chrome operation fail at a chosen
;;; point, from the test thread, with no hook in src/. While installed it swaps
;;; global definitions (as the request observer does, inside which it is
;;; installed): create-chrome and draw-chrome bind *CHROME-OPERATION*; paint
;;; (inside prepare-buffer, after the wl_buffer exists), wl-surface-attach
;;; (inside emit-buffer) and record-chrome (after emit-buffer returned and
;;; the slots changed) can fire an armed fault; apply-chrome records and
;;; muffles each warning it signals, and the live table's keys when a fault
;;; fired in it. A fault fires once: firing disarms it. The kit's state is
;;; read and written under its lock, from both threads.

(defvar *chrome-operation* nil
  "On the WM thread, while a create or a draw runs under the fault kit:
\(OPERATION ITEM), OPERATION :create or :draw.")

(defstruct (fault-kit (:constructor make-fault-kit ()))
  (lock (sb-thread:make-mutex :name "orrery fault kit"))
  (armed nil)                           ; (name point operation kind), or nil
  (fired '())                           ; names of the faults fired, newest first
  (unsettled nil)                       ; a fault fired in the apply-chrome under way
  (keys-after '()))                     ; (name . live keys after its apply-chrome)

(defvar *fault-kit* nil
  "The installed fault kit, or NIL. Set globally, not bound: the WM thread
reads it.")

(defun in-fault-kit (function)
  "FUNCTION called on the installed fault kit under its lock; nil when none
is installed."
  (let ((kit *fault-kit*))
    (when kit
      (sb-thread:with-mutex ((fault-kit-lock kit))
        (funcall function kit)))))

(defun arm-fault (name point &key operation kind)
  "Arm the fault NAME: the next time POINT (:paint, :attach or :record) is
reached in a chrome OPERATION (:create or :draw; nil for either) on an item of
KIND (:ring or :bar; nil for either), it fails, once."
  (in-fault-kit (lambda (kit) (setf (fault-kit-armed kit) (list name point operation kind)))))

(defun claim-fault (point)
  "On the WM thread: the name of the armed fault POINT reached now fires, which
disarms it; nil if none."
  (destructuring-bind (&optional operation item) *chrome-operation*
    (in-fault-kit
     (lambda (kit)
       (destructuring-bind (&optional name at wanted-operation kind) (fault-kit-armed kit)
         (when (and name operation (eq at point)
                    (member wanted-operation (list nil operation))
                    (member kind (list nil (chrome-key-kind (chrome-item-key item)))))
           (setf (fault-kit-armed kit) nil
                 (fault-kit-unsettled kit) name)
           (push name (fault-kit-fired kit))
           name))))))

(defun fire-fault (name point surface)
  "Mark the request record with the fault NAME, fired at POINT in the current
operation on SURFACE, and signal it."
  (destructuring-bind (operation item) *chrome-operation*
    (record-request (list :fault name point operation (chrome-item-key item) surface)))
  (error "orrery test: fault ~S injected at ~S." name point))

(defun operation-surface ()
  "The wl_surface the current operation draws on: in a draw, its key's live
chrome-surface's; nil in a create."
  (destructuring-bind (operation item) *chrome-operation*
    (when (eq operation :draw)
      (let ((chrome-surface (gethash (chrome-item-key item) (wm-chrome *wm*))))
        (and chrome-surface (chrome-surface-surface chrome-surface))))))

(defun operation-swap (symbol operation)
  "SYMBOL's definition, a chrome operation (WM ITEM), wrapped to bind
*CHROME-OPERATION* to OPERATION and the item."
  (let ((original (fdefinition symbol)))
    (cons symbol (lambda (wm item)
                   (let ((*chrome-operation* (list operation item)))
                     (funcall original wm item))))))

(defun fault-swap (symbol point timing surface-of &key (only-if (constantly t)))
  "SYMBOL's definition wrapped to fire a fault armed for POINT, :before or
:after (TIMING) the original, when ONLY-IF holds for the call's arguments;
SURFACE-OF gives the mark's wl_surface from them."
  (let ((original (fdefinition symbol)))
    (cons symbol
          (lambda (&rest arguments)
            (flet ((fault ()
                     (let ((name (and (funcall only-if arguments) (claim-fault point))))
                       (when name
                         (fire-fault name point (funcall surface-of arguments))))))
              (ecase timing
                (:before (fault) (apply original arguments))
                (:after (multiple-value-prog1 (apply original arguments) (fault)))))))))

(defun settling-swap ()
  "apply-chrome wrapped to record, once it ends however it ends, the live
table's keys if a fault fired in it."
  (let ((original (fdefinition 'apply-chrome)))
    (cons 'apply-chrome
          (lambda (wm operations)
            (unwind-protect (funcall original wm operations)
              (let ((keys (loop for key being the hash-keys of (wm-chrome wm) collect key)))
                (in-fault-kit (lambda (kit)
                                (let ((name (shiftf (fault-kit-unsettled kit) nil)))
                                  (when name
                                    (push (cons name keys) (fault-kit-keys-after kit))))))))))))

(defun fault-swaps ()
  "The definitions the fault kit installs, (SYMBOL . FUNCTION)."
  (list (operation-swap 'orrery.wm::create-chrome :create)
        (operation-swap 'orrery.wm::draw-chrome :draw)
        (fault-swap 'paint :paint :after (lambda (arguments)
                                           (declare (ignore arguments))
                                           (operation-surface)))
        (fault-swap *attach* :attach :after #'first :only-if #'second)
        (fault-swap 'record-chrome :record :before
                    (lambda (arguments) (chrome-surface-surface (second arguments))))
        (settling-swap)))

(defun call-with-fault-kit (thunk)
  "Call THUNK with a fresh fault kit installed; afterwards, also on a non-local
exit, restore every definition and uninstall it. Install it inside the request
observer, so the attach it wraps is the observer's."
  (when *fault-kit*
    (error "A fault kit is already installed."))
  (setf *fault-kit* (make-fault-kit))
  (unwind-protect (call-with-definitions (fault-swaps) thunk)
    (setf *fault-kit* nil)))

(defmacro with-fault-kit (&body body)
  "Run BODY with the fault kit installed (CALL-WITH-FAULT-KIT)."
  `(call-with-fault-kit (lambda () ,@body)))

(defun fault-count (name)
  "How many times the fault NAME fired."
  (in-fault-kit (lambda (kit) (count name (fault-kit-fired kit)))))

(defun keys-after-fault (name)
  "(NAME . KEYS): the live table's keys once the apply-chrome the fault NAME
fired in ended; nil if none did."
  (in-fault-kit (lambda (kit) (assoc name (fault-kit-keys-after kit)))))

(defun check-fault-contained (name contained skipped)
  "Check what the test thread sees of the fault NAME, armed after the WM thread
had contained CONTAINED failures and skipped SKIPPED errors: it fired once;
apply-chrome's containment stopped one more; the live table lacked the item's
key when that apply-chrome ended; no error escaped render (nothing more was
skipped); the WM is connected."
  (let ((key (fifth (fault-mark name (observed-requests))))
        (after (keys-after-fault name)))
    (is (= 1 (fault-count name)) "fault ~S fired ~D times, not once" name (fault-count name))
    (is (= (1+ contained) (length (contained-errors)))
        "fault ~S: ~D failures contained, not one: ~S"
        name (- (length (contained-errors)) contained) (nthcdr contained (contained-errors)))
    (is-true after "fault ~S: no apply-chrome ended after it fired" name)
    (is (not (member key (rest after) :test #'equal))
        "fault ~S: the live table still held ~S" name key)
    (is (= skipped (length (skipped-errors)))
        "fault ~S: errors escaped render: ~{~A~^; ~}" name (nthcdr skipped (skipped-errors)))
    (is-true (wm-alive-p) "fault ~S: river ended the session" name)))

(defun inject (name point action &key operation kind)
  "Arm the fault NAME (ARM-FAULT with POINT, OPERATION, KIND), call ACTION,
which causes the render it fires in, and check it was contained."
  (let ((contained (length (contained-errors)))
        (skipped (length (skipped-errors))))
    (arm-fault name point :operation operation :kind kind)
    (funcall action)
    (check-fault-contained name contained skipped)))

(defparameter *chrome-faults* '(:prepare :create-attach :ring-redraw-attach :bar-redraw-record)
  "The faults CHROME-FAILURES-ARE-CONTAINED injects, in order.")

(test chrome-failures-are-contained
  "Steps 3 and 4 of the headless test (design § Headless river test; PHASE-12
EX-3, EX-4). A fault is injected once at each of four points: in prepare-buffer
after the wl_buffer exists (a tab switch's redraws); after the attach in a
create (the next render recreates the item the first fault removed); after the
attach in a ring strip's redraw (focus moving to the visible side-by-side
window A, leaving the active tab C in place); in record-chrome on the tab bar's
redraw (focus returning to that still-active tab, redrawing the bar), after the
commit. Each is contained: one contained failure, the item absent, the session alive,
every object the failed operation made destroyed (wl-buffer-destroy, and
wl-surface-destroy with the role), in the render or the next as the side of the
commit decides. orrery requests no
render after a failure: the test causes each next one. Then a render recreates
the bar; a tab switch replaces its buffer and river sends wl-buffer-release
for it. Over the whole record, syncs pair with commits and every unmapping
emit is a null attach."
  (with-skipped-wm-errors
    (with-chrome-session (leaves)
      (with-fault-kit
        (flet ((focus-on (name) (lambda () (focus-leaf name leaves))))
          ;; Step 3.
          (inject :prepare :paint (focus-on 'c))
          ;; The keys are read in the sequence whose render creates again what
          ;; :prepare removed: a sequence only to read them would render first,
          ;; and could leave :create-attach nothing to create.
          (let ((removed (fifth (fault-mark :prepare (observed-requests))))
                (live '()))
            (inject :create-attach :attach
                    (lambda () (setf live (in-wm-settled (live-chrome-keys))))
                    :operation :create)
            (is (not (member removed live :test #'equal))
                "an extra render recreated ~S after the :prepare fault removed it" removed))
          (inject :ring-redraw-attach :attach (focus-on 'a) :operation :draw :kind :ring)
          (inject :bar-redraw-record :record (focus-on 'c) :operation :draw :kind :bar))
        ;; Step 4. A render recreates the bar on a new surface; a tab switch
        ;; replaces its buffer, which river then releases.
        (in-wm-settled nil)
        (let* ((failed-surface (sixth (fault-mark :bar-redraw-record (observed-requests))))
               (bar (first (root-container-ids)))
               (surface (live-bar-surface bar))
               (buffer (bar-buffer-proxy bar)))
          (is-true buffer "the bar was not created again")
          (is (not (eq surface failed-surface)) "the bar is still on the surface that failed")
          (focus-leaf 'b leaves)
          (is (not (eq buffer (bar-buffer-proxy bar))) "the tab switch left the bar's buffer")
          (is-true (and buffer (await-release-of buffer))
                   "river never released the recreated bar's replaced buffer"))
        (let ((entries (observed-requests)))
          (dolist (name *chrome-faults*)
            (check-fault-cleanup name entries))
          (check-syncs-pair-with-commits entries)
          (check-null-attaches entries (removed-surfaces entries)))
        (is-true (wm-alive-p) "river ended the session")))))

;;; Bars are keyed by container id, not by plan order (SL-009 PHASE-04 EX-9):
;;; a container made earlier in the plan leaves the other bars' surfaces alone.

(test a-bar-keeps-its-surface-when-a-container-is-made-before-it
  (with-chrome-session (leaves)
    (in-wm-settled (install-tree '(share-h () c (tabbed () a) (tabbed () b) d) leaves))
    (destructuring-bind (first second) (root-container-ids)
      (let ((first-surface (live-bar-surface first))
            (second-surface (live-bar-surface second)))
        (is-true (and first-surface second-surface) "an earlier bar has no surface")
        (in-wm-settled
          (edit-tree (presented-cell)
                     (lambda (tree)
                       (tree-group tree (leaf 'c leaves) (list (leaf 'c leaves)) 'tabbed))))
        (destructuring-bind (new first-again second-again) (root-container-ids)
          (is (equal (list first second) (list first-again second-again))
              "the edit changed the earlier containers' ids")
          (is (eq first-surface (live-bar-surface first)) "the first bar moved to another surface")
          (is (eq second-surface (live-bar-surface second)) "the second bar moved to another surface")
          (let ((new-surface (live-bar-surface new)))
            (is-true new-surface "the new container has no bar")
            (is (not (member new-surface (list first-surface second-surface)))
                "the new bar took over an earlier bar's surface")))))))

;;; A press on a folded strip (SL-024, EX-6, design § The press). River hit tests
;;; the frame and reports shell_surface_interaction only where a surface's input
;;; region holds the point, so the region, river's name for the strip and the
;;; frame the press produces are all witnessed end to end. The strip here stands
;;; for a container, so its caption names the container's active window and the
;;; child it folds, and its press names a window inside it. The tree is an
;;; accordion: the focused window open with a title, a nested container folded.

(defun live-bar-of-subject (subject)
  "The live chrome-surface of the bar that takes a press for SUBJECT, a window or
a container, or nil."
  (in-wm (loop for chrome being the hash-values of (wm-chrome *wm*)
               for item = (chrome-surface-item chrome)
               when (and item (find subject (chrome-item-press-regions item)
                                    :key #'press-region-subject))
                 return chrome)))

(defun settled-bar-of (subject)
  "The placed bar of the settled plan whose bar's subject is SUBJECT, or nil."
  (in-wm (find subject (placed-bars (current-plan))
               :key (lambda (placed) (bar-subject (placed-bar-bar placed))))))

(defun item-box (item)
  "The (x y width height) box ITEM places, its origin and size."
  (let ((origin (chrome-item-origin item)))
    (list (second origin) (third origin)
          (chrome-item-width item) (chrome-item-height item))))

(defun fills-on-row (item row)
  "The (start . end) column spans of ITEM's :fill steps that hold ROW."
  (loop for (op x y width height) in (chrome-item-picture item)
        when (and (eq op :fill) (<= y row) (< row (+ y height)))
          collect (cons x (+ x width))))

(defun covered-columns (spans width)
  "How many of the columns below WIDTH some span of SPANS holds."
  (loop for column below width
        count (loop for (start . end) in spans
                    thereis (and (<= start column) (< column end)))))

(defun uncovered-rows (item)
  "The rows of ITEM's box its :fill steps leave partly or wholly unpainted."
  (loop with width = (chrome-item-width item)
        for row below (chrome-item-height item)
        unless (= width (covered-columns (fills-on-row item row) width))
          collect row))

(defun strip-rendered-p (surface entries)
  "True when a commit on SURFACE lies in a render bracket ENTRIES close: river
holds input that arrives during a render until it finishes."
  (let ((commit (find-if (lambda (entry) (request-on-p entry *commit* surface))
                         entries)))
    (and commit
         (some (lambda (bracket) (member commit bracket :test #'eq))
               (render-brackets entries)))))

(defun bar-coverage-problems (wm)
  "What leaves a bar of WM's live chrome partly unpainted: a row of its box its
own fills do not cover. A blank seam between two abutting bars shows as such a
row, and so does a bar whose face colour went missing."
  (loop for chrome being the hash-values of (wm-chrome wm)
        for item = (chrome-surface-item chrome)
        when (and item (eq :bar (chrome-key-kind (chrome-item-key item))))
          append (let ((rows (uncovered-rows item)))
                   (when rows
                     (list (format nil "the bar ~S leaves rows ~S unpainted"
                                   (chrome-item-key item) rows))))))

(test a-press-on-a-folded-strip-opens-its-child
  "The strip of a folded container, on a real connection: its committed input
region is its placed box (a checked reading generalised from the selection
outline's, so a failure separates region from routing), the caption names the
container's active window and its folded count, a render-finish closes the
render its commit is in, an unbound left press inside the box reaches the WM,
river names the strip's surface, and the frame the press produces focuses the
container's window with the container open, every bar of it fully painted."
  (with-spawn-rule
    (with-session (display (chrome-test-style))
      (with-all-requests-observed
        (with-observer
          (spawn-windows 3)
          (await-plan-sizes)
          (let* ((leaves (named-windows '(a b c)))
                 (a (leaf 'a leaves))
                 (b (leaf 'b leaves)))
            (in-wm-settled (install-tree '(accordion () a (share-v () b c)) leaves)
                           (setf (seat-focus (current-seat) (presented-cell)) a))
            (let ((group (in-wm (tree-container-of (current-tree) b))))
              (is-true group "fixture: b is in a nested container")
              (is (eq :strip (bar-kind (placed-bar-bar (settled-bar-of group))))
                  "fixture: the nested container is folded")
              (let* ((chrome (live-bar-of-subject group))
                     (item (chrome-surface-item chrome))
                     (child (press-region-window
                             (first (chrome-item-press-regions item))))
                     (surface (chrome-surface-surface chrome))
                     (role (chrome-surface-role chrome))
                     (box (placed-bar-box (settled-bar-of group))))
                (is-true chrome "the folded container's strip never reached river")
                (is (equal box (item-box item))
                    "the strip's live box ~S is not the plan's ~S" (item-box item) box)
                (is (string= "foot +1"
                             (second (find :text (chrome-item-picture item) :key #'first)))
                    "the strip's caption is ~S" (chrome-item-picture item))
                (check-no-problems
                 (input-region-problems surface (list 0 0 (third box) (fourth box))
                                        (observed-requests))
                 "the strip's input region")
                (is-eventually (strip-rendered-p surface (observed-requests))
                               "the strip's commit never closed a render")
                (with-held-modifiers (display)
                  (with-virtual-pointer (display)
                    (click-at (+ (first box) (floor (third box) 2))
                              (+ (second box) (floor (fourth box) 2)))
                    (is-eventually (eq child (primary-seat-focus))
                                   "the press did not focus ~S; focus is ~S"
                                   child (primary-seat-focus))
                    (is-true (member role (observed-surface-interactions) :test #'eq)
                             "river never named the strip's surface")
                    (is-eventually (eq :title (bar-kind (placed-bar-bar
                                                         (settled-bar-of group))))
                                   "the press did not open the container")
                    (check-no-problems (bar-coverage-problems *wm*)
                                       "the bars' paint")))))
            (is-true (wm-alive-p) "river ended the session")))))))

(test a-press-on-a-tab-shows-its-window
  "A shared tab bar on a real connection: an unbound left press on the tab of a
covered window reaches the WM with the press's own position, focuses that window
and not a neighbour's, and shows it (CHR-036, IMP-067)."
  (with-spawn-rule
    (with-session (display (chrome-test-style))
      (with-observer
        (spawn-windows 3)
        (await-plan-sizes)
        (let* ((leaves (named-windows '(a b c)))
               (b (leaf 'b leaves)))
          (in-wm-settled (install-tree '(tabbed () a b c) leaves)
                         (setf (seat-focus (current-seat) (presented-cell))
                               (leaf 'a leaves)))
          (destructuring-bind (x y width height)
              (placed-bar-box (settled-bar-of (in-wm (current-tree))))
            (with-held-modifiers (display)
              (with-virtual-pointer (display)
                (click-at (+ x (floor width 2)) (+ y (floor height 2)))
                (is-eventually (eq b (primary-seat-focus))
                               "the press on b's tab left the focus on ~S"
                               (primary-seat-focus))
                (is-eventually (in-wm (placement-visible-p
                                       (plan-placement (current-plan) b)))
                               "the pressed tab's window is not shown"))))
          (is-true (wm-alive-p) "river ended the session"))))))
;;; The round trip of a minimised window (SL-036 PHASE-10)

(test a-press-on-a-minimised-windows-bar-brings-it-back
  "River hides a window that is minimised, its client alive, and delivers a press on its
bar, after which the window is shown again, open and in focus."
  (with-spawn-rule
    (with-session (display (chrome-test-style))
      (with-all-requests-observed
        (with-observer
          (spawn-windows 2)
          (await-plan-sizes)
          (let* ((leaves (named-windows '(a b)))
                 (b (leaf 'b leaves)))
            (flet ((sent (request)
                     (count-if (lambda (entry) (request-on-p entry request (window-proxy b)))
                               (observed-requests))))
              (in-wm-settled (minimise-item *wm* (presented-cell) b))
              (is-eventually (plusp (sent 'rwm:river-window-v1-hide)) "b was never hidden")
              (let ((bar (live-bar-of-subject b))
                    (box (placed-bar-box (settled-bar-of b))))
                (is-true bar "b has no bar")
                (is-eventually (strip-rendered-p (chrome-surface-surface bar)
                                                 (observed-requests))
                               "the bar's commit never closed a render")
                (let ((shows (sent 'rwm:river-window-v1-show)))
                  (with-held-modifiers (display)
                    (with-virtual-pointer (display)
                      (click-at (+ (first box) (floor (third box) 2))
                                (+ (second box) (floor (fourth box) 2)))
                      (is-eventually (eq b (primary-seat-focus))
                                     "the press left the focus on ~S" (primary-seat-focus))
                      (is-eventually (< shows (sent 'rwm:river-window-v1-show))
                                     "b was never shown again"))))
                (is (null (in-wm (cell-suppressed-windows (presented-cell)))))))
            (is-true (wm-alive-p) "river ended the session")))))))

;;; Orrery's own message (SL-057)

(defun call-watching-message (function)
  "Call FUNCTION while each render of the WM tells whether orrery's message has a
surface. FUNCTION gets SHOWN and GONE, semaphores signalled by the first render that
leaves one with a buffer and the first after it that leaves none, and a function of
no arguments that answers, as two values, the message first shown, (TEXT . END), and
when it was gone. Nothing is asked of the WM for any of it."
  (let ((shown (sb-thread:make-semaphore :name "test message shown"))
        (gone (sb-thread:make-semaphore :name "test message gone"))
        (message nil)
        (gone-at nil)
        (render #'orrery.wm::render))
    (call-with-definitions
     (list (cons 'orrery.wm::render
                 (lambda (wm)
                   (funcall render wm)
                   (let ((surface (gethash (orrery.model::message-key) (wm-chrome wm))))
                     (cond ((and (not message) surface (chrome-surface-buffer surface))
                            (setf message (orrery.wm::wm-message wm))
                            (sb-thread:signal-semaphore shown))
                           ((and message (not gone-at) (not surface))
                            (setf gone-at (get-internal-real-time))
                            (sb-thread:signal-semaphore gone)))))))
     (lambda ()
       (funcall function shown gone (lambda () (values message gone-at)))))))

(defun check-press-shows-a-message-that-goes (display key said)
  "Check that pressing KEY in DISPLAY maps a surface for orrery's message SAID, and
that with nothing further done it is gone, no sooner than the message's end."
  (call-watching-message
   (lambda (shown gone seen)
     (press display key)
     (is-true (sb-thread:wait-on-semaphore shown :timeout 5) "no message surface")
     (is-true (sb-thread:wait-on-semaphore gone :timeout 5) "the message stayed")
     (multiple-value-bind (message gone-at) (funcall seen)
       (is (equal said (car message)))
       (is (or (not gone-at) (>= gone-at (cdr message)))
           "the message went before its time")))))

(test a-message-appears-and-goes-by-itself
  "A press for a tool command whose program is missing, on a real river, with no
noctalia and with one that fails."
  (with-saved-values (*root-keymap* *message-seconds*)
    (setf *root-keymap* (test-keymap "Super+p" 'test-tool-command)
          *message-seconds* 1/2)
    (with-session (display)
      (wait-for-seat)
      (let* ((absent (path-holding))
             (failing (path-holding))
             (ran (format nil "~A/ran" failing)))
        (write-script (format nil "~A/noctalia" failing)
                      (format nil ": >'~A'; exit 1" ran))
        (dolist (path (list absent failing))
          ;; what types the key
          (link-program "env" path)
          (link-program "wtype" path)
          (with-environment-variable ("PATH" path)
            (check-press-shows-a-message-that-goes
             display "Super+p"
             "test-tool-command needs orrery-test-tool, which is not on PATH")))
        (is-true (probe-file ran) "the failing noctalia was never run")))))
