;;;; Window-claim fixtures: a WM to claim in, windows waiting on a claim, and
;;;; the faults that leave one half placed. The wait is bound by each fixture
;;;; (STD-001) and times are stated (STD-004). No wake service runs, so a wake is set
;;;; and nothing comes of it.

(in-package #:orrery/tests)

(defun claim-wm ()
  "A WM with a seat that has the focus on a window of the current context, a
context \"web\" that is not current, and an empty pad \"pad\"."
  (destructuring-bind (a) (adopted-windows :a)
    (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                 :contexts (list (list :name "web")) :pads '()
                 :seats (list (make-seat :primary)))))

(defun offering-activation (wm)
  "WM with the activation global bound, and the display SEND flushes."
  (setf (slot-value wm 'orrery.wm::activation-manager) :activation-manager
        (slot-value wm 'orrery.wm::display) :display)
  wm)

(defun seconds-of-time (n)
  "N seconds in internal time units, for times stated by a test."
  (* n internal-time-units-per-second))

(defun wakes-in (wm now)
  "The seconds after NOW of each wake set in WM, soonest first."
  (mapcar (lambda (instant) (/ (- instant now) internal-time-units-per-second))
          (wakes-instants (wm-wakes wm))))

(defun held-window-claim (wm key &rest arguments
                          &key (context (current-context wm)) &allow-other-keys)
  "A claim in WM for CONTEXT under KEY, accepting app id \"notes\", with a token
river accepts for 100 s unless ARGUMENTS, keywords of ADD-WINDOW-CLAIM, say
otherwise."
  (apply #'orrery.wm::add-window-claim
         key (app-id-p "notes") context
         (append (alexandria:remove-from-plist arguments :context)
                 (list :token "token" :lifetime 100 :wm wm
                       :token-expiry (+ (get-internal-real-time)
                                        (seconds-of-time 100))))))

(defun adopt-at (wm now &optional (seconds 0) &rest keys)
  "ADOPT-WINDOWS of WM, SECONDS after NOW; KEYS are its other keywords."
  (apply #'adopt-windows wm :now (+ now (seconds-of-time seconds)) keys))

(defmacro with-claim-wm ((wm now) &body body)
  "Run BODY with WM a CLAIM-WM that lets a window wait up to 10 s, and NOW the
time its claims are made at."
  `(let* ((orrery.wm:*activation-wait* 10)
          (,wm (claim-wm))
          (,now (get-internal-real-time)))
     (declare (ignorable ,now))
     ,@body))

(defmacro with-held-window ((wm window now &optional (requests (gensym)))
                            (&rest claim-arguments) &body body)
  "Run BODY with WM a CLAIM-WM whose window WINDOW, of app id \"foot\" and id
\"h\", was adopted at NOW and waits up to 10 s for the claim :NOTES, made with
CLAIM-ARGUMENTS as HELD-WINDOW-CLAIM takes them. REQUESTS are the adoption's."
  `(with-claim-wm (,wm ,now)
     (held-window-claim ,wm :notes ,@claim-arguments)
     (let* ((,window (arriving-window ,wm "foot" :id "h"))
            (,requests (adopt-at ,wm ,now)))
       (declare (ignorable ,requests))
       ,@body)))

(defun waiting-p (wm window)
  (orrery.wm::pending-hold-p wm window))

(defun placed-in-p (wm context window)
  (cell-holds-window-p (cell-of wm context) window))

(defmacro with-failing-placement ((&key (call 1)) &body body)
  "Run BODY with the CALLth placement into a context signalling."
  `(with-fault ('orrery.wm::place-in-context :call ,call :at :before)
     ,@body))

;;; A bound window a command attached, whose hold entry a fault left in place

(defmacro with-attached-bound-window ((wm failing attached now ran) &body body)
  "Run BODY with WM a CLAIM-WM whose windows FAILING and ATTACHED were held at
NOW for the claim :NOTES. ATTACHED then sent the claim's token, so the claim is
bound to it, and a command attached it to \"web\". Each release step since has
ended at FAILING's placement, before ATTACHED's turn, so ATTACHED keeps its hold
entry. RAN collects the windows the claim's callback ran for."
  `(let ((,ran '()))
     (with-claim-wm (,wm ,now)
       (held-window-claim ,wm :notes
                          :callback (lambda (window) (push window ,ran)))
       (let ((,failing (arriving-window ,wm "foot"))
             (,attached (arriving-window ,wm "foot")))
         (adopt-at ,wm ,now)
         (send-activation ,wm ,attached)
         (with-failing-placement ()
           (is (calls-named :error (adopt-at ,wm ,now 10))
               "fixture: no placement failed"))
         (attach-to-context ,wm (wm-seat ,wm) (list ,attached)
                            (find-context ,wm "web"))
         (held-window-claim ,wm :other)
         (with-failing-placement ()
           (is (calls-named :error (adopt-at ,wm ,now 10))
               "fixture: no placement failed"))
         ,@body))))
