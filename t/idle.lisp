;;;; Idleness (IMP-251): one idle notification per live seat while the notifier
;;;; is bound, and what its events record. No compositor: requests are recorded,
;;;; events are called as river would.

(in-package #:orrery/tests)

(def-suite* idle :in :unit)

(defparameter *idle-requests*
  '((:get . idle:ext-idle-notifier-v1-get-idle-notification)
    (:destroy . idle:ext-idle-notification-v1-destroy)
    (:destroy-seat . rwm:river-seat-v1-destroy)
    (:seat-release . wl:wl-seat-release)
    (:manage-dirty . rwm:river-window-manager-v1-manage-dirty))
  "The requests idle notifications send, and those a reap sends after them, by
the keyword REQUESTS-SENT records them under.")

(defun idle-sent (thunk)
  "The names of the *IDLE-REQUESTS* that THUNK sends, oldest first."
  (mapcar #'first (requests-sent *idle-requests* thunk)))

(defmacro with-watched-seat ((seat wm now) &body body)
  "Run BODY with SEAT, the seat of WM, watched for 300 ms without input since the
clock said 1000; NOW is the clock, which BODY may setf."
  `(with-saved-values (*idle-timeout*)
     (setf *idle-timeout* 300)
     (with-clock (clock-instant ,now 1000)
       (let* ((,seat (make-seat :seat))
              (,wm (make-test-wm :seats (list ,seat) :idle-notifier :notifier)))
         (setf (seat-wl-seat ,seat) (make-instance 'wl:wl-seat :version 5))
         (idle-sent (lambda () (reconcile-idle-notifications ,wm)))
         ,@body))))

(defun send-idle-event (wm seat event)
  "The names of the requests sent when river sends EVENT of SEAT's notification."
  (idle-sent (lambda ()
               (let ((*wm* wm)) (funcall event (seat-idle-notification seat))))))

(test a-seat-is-watched-once-with-the-timeout
  (with-saved-values (*idle-timeout*)
    (setf *idle-timeout* 300)
    (let* ((seat (make-seat :seat))
           (wm (make-test-wm :seats (list seat) :idle-notifier :notifier)))
      (flet ((sent () (requests-sent *idle-requests*
                                     (lambda () (reconcile-idle-notifications wm)))))
        (is (null (sent)) "a seat without a wl_seat was watched")
        (setf (seat-wl-seat seat) :wl-seat)
        (let ((requests (sent)))
          (is (equal (list (list :get :notifier (seat-idle-notification seat) 300 :wl-seat))
                     requests)))
        (is (null (sent)) "the seat was watched twice")))))

(test without-the-notifier-idleness-is-unknown
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (setf (seat-wl-seat seat) :wl-seat)
    (is (null (idle-sent (lambda () (reconcile-idle-notifications wm)))))
    (is (null (seat-idleness seat)))
    (is (null (snapshot-idleness (state-snapshot wm))))))

(test an-idle-spell-begins-at-the-last-input-and-ends-at-the-next
  (with-watched-seat (seat wm now)
    (is (equal '(:idle nil :since 1000) (seat-idleness seat)))
    (setf now 5300)
    (is (equal '(:manage-dirty)
               (send-idle-event wm seat #'idle:ext-idle-notification-v1-idled)))
    (is (equal '(:idle t :since 5000) (snapshot-idleness (state-snapshot wm))))
    (is (null (wm-actors wm)) "going idle was somebody's act")
    (setf now 9000)
    (is (equal '(:manage-dirty)
               (send-idle-event wm seat #'idle:ext-idle-notification-v1-resumed)))
    (is (equal '(:idle nil :since 9000) (seat-idleness seat)))
    (is (equal '(:user) (wm-actors wm)))))

(test a-stopping-wm-asks-for-no-sequence-when-the-user-goes-idle
  (with-watched-seat (seat wm now)
    (setf (wm-stopping wm) :leaving)
    (is (null (send-idle-event wm seat #'idle:ext-idle-notification-v1-idled)))))

(test a-changed-timeout-watches-the-seat-anew
  "The user is there, or the new notification would never say the spell ended."
  (with-watched-seat (seat wm now)
    (setf now 5300)
    (send-idle-event wm seat #'idle:ext-idle-notification-v1-idled)
    (setf now 6000
          *idle-timeout* 400)
    (is (equal '(:destroy :get)
               (idle-sent (lambda () (reconcile-idle-notifications wm)))))
    (is (equal '(:idle nil :since 6000) (seat-idleness seat)))
    (setf *idle-timeout* 500)
    (idle-sent (lambda () (reconcile-idle-notifications wm)))
    (is (equal '(:idle nil :since 6000) (seat-idleness seat))
        "a spell of activity began again")))

(test a-removed-seat-is-watched-no-more
  (with-test-root ((test-keymap))
    (with-watched-seat (seat wm now)
      (mark-seat-removed seat)
      (is (equal '(:destroy :seat-release :destroy-seat)
                 (idle-sent (lambda () (reap-removed-seats wm))))))))
