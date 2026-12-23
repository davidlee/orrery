;;;; Window claims (SL-030, SL-052): recognising a window and placing it are two
;;;; steps. A claim names where its window goes, floats it only with a box, and
;;;; writes its attributes before placing it. The claims of pads are tested with
;;;; the pads.

(in-package #:orrery/tests)

(def-suite* claims :in :unit)

;;; Making a claim

(test a-claim-with-a-bad-box-or-attribute-patch-signals-and-stores-nothing
  (let* ((wm (make-pad-wm :pads '()))
         (pad (find-context wm "pad")))
    (dolist (arguments '((:box (0 0 0 1/2))
                         (:attributes (("role" . 42)))
                         (:attributes (("not a key" . "x")))
                         (:attributes "role=editor")))
      (signals error
        (apply #'orrery.wm::add-window-claim :notes (app-id-p "notes") pad
               :lifetime 100 :wm wm arguments))
      (is (null (orrery.wm::wm-window-claims wm))
          "a claim made with ~S was stored" arguments))))

(test a-caller-changing-its-data-after-the-claim-is-made-does-not-change-the-claim
  ;; The claim's own copy of the hold app ids is read from it: which windows they
  ;; hold is stated by the hold tests.
  (let* ((wm (make-pad-wm :pads '()))
         (role (copy-seq "editor"))
         (tag (copy-seq "one"))
         (entry (cons (copy-seq "role") role))
         (patch (list entry (list (copy-seq "tags") tag) (list (copy-seq "gone"))))
         (app-id (copy-seq "term"))
         (app-ids (list app-id))
         (claim (orrery.wm::add-window-claim
                 :notes (app-id-p "notes") (current-context wm)
                 :attributes patch :hold-app-ids app-ids
                 :lifetime 100 :wm wm)))
    (mapc #'nstring-upcase (list (car entry) role tag app-id))
    (setf (cdr entry) "other"
          (first app-ids) "other"
          (rest patch) nil)
    (is (equal '("term") (orrery.wm::window-claim-hold-app-ids claim))
        "the claim's app ids followed the caller's: ~S"
        (orrery.wm::window-claim-hold-app-ids claim))
    (let ((window (arriving-window wm "notes")))
      ;; A record that gained the key the patch deletes, as a held window's may.
      (setf (window-attributes window) (list (cons "gone" "yet")))
      (adopt-windows wm)
      (is (equal '(("role" . "editor") ("tags" "one")) (window-attributes window))
          "the window was written ~S" (window-attributes window)))))

;;; Admitting a claimed window

(defun claim-wm ()
  "A WM with a seat that has the focus on a window of the current context, a
context \"web\" that is not current, and an empty pad \"pad\"."
  (destructuring-bind (a) (adopted-windows :a)
    (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                 :contexts (list (list :name "web")) :pads '()
                 :seats (list (make-seat :primary)))))

(test a-claim-without-a-box-places-its-window-in-its-context
  (let* ((wm (claim-wm))
         (current (current-context wm)))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") current
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (is (cell-holds-window-p (context-cell current) window)
          "the window is not in its claim's context")
      (is (not (floating-in-p current window))
          "a claim without a box floated its window")
      (is (eq window (primary-focus wm))
          "the window claimed for the current context did not take the focus"))))

(test a-claim-for-another-context-places-its-window-there-without-the-focus
  (let* ((wm (claim-wm))
         (current (current-context wm))
         (web (find-context wm "web"))
         (focus (primary-focus wm)))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") web
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm)
      (is (equal (list web) (window-contexts wm window))
          "the window is not in its claim's context alone")
      (is (eq current (current-context wm)) "the claim switched context")
      (is (eq focus (primary-focus wm))
          "a window placed in another context took the focus"))))

(test a-quiet-adoption-or-a-mark-leaves-the-focus-where-it-was
  (loop for (label prepare)
          in (list (list "a quiet adoption"
                         (lambda (wm window)
                           (declare (ignore window))
                           (setf (orrery.wm::wm-quiet-adoption-p wm) t)))
                   (list "a window that asked to be minimised"
                         (lambda (wm window)
                           (declare (ignore wm))
                           (setf (orrery.wm::window-minimize-requested-p window) t))))
        do (let* ((wm (claim-wm))
                  (current (current-context wm))
                  (focus (primary-focus wm)))
             (orrery.wm::add-window-claim :notes (app-id-p "notes") current
                                          :lifetime 100 :wm wm)
             (let ((window (arriving-window wm "notes")))
               (funcall prepare wm window)
               (adopt-windows wm)
               (is (cell-holds-window-p (context-cell current) window)
                   "~A: the window is not in its claim's context" label)
               (is (eq focus (primary-focus wm))
                   "~A: the window took the focus" label)))))

(test a-claimed-window-carries-its-attributes-when-it-is-placed
  ;; Each placement is watched as it runs: a float at the claim's box, and a
  ;; normal placement in the claim's context.
  (loop for (box placement) in (list (list *float-box* 'orrery.wm::add-floating)
                                     (list nil 'orrery.wm::place-in-context))
        do (let* ((wm (claim-wm))
                  (pad (find-context wm "pad"))
                  (window nil)
                  (seen '()))
             (orrery.wm::add-window-claim :notes (app-id-p "notes") pad
                                          :box box
                                          :attributes '(("role" . "editor"))
                                          :lifetime 100 :wm wm)
             (setf window (arriving-window wm "notes"))
             (call-with-definitions
              (list (cons placement
                          (lambda (place &rest arguments)
                            (push (window-attributes window) seen)
                            (apply place arguments))))
              (lambda () (adopt-windows wm))
              :wrapping t)
             (is (equal '((("role" . "editor"))) seen)
                 "box ~S: placement saw ~S" box seen)
             (is (equalp box (floating-box-form pad window))
                 "box ~S: the window floats at ~S"
                 box (floating-box-form pad window)))))

(test attributes-that-no-longer-fit-are-warned-of-once-and-the-window-is-placed-untagged
  ;; The claim's patch fits a fresh window, but not the full record this one has
  ;; gained since. The retried adoption does not warn again.
  (let* ((wm (claim-wm))
         (web (find-context wm "web"))
         (full (loop for i below +max-attribute-keys+
                     collect (cons (format nil "k~2,'0D" i) "v"))))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") web
                                 :attributes '(("role" . "editor"))
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (setf (window-attributes window) full)
      (let* ((requests (append (adopt-windows wm :signals '(:set-tiled))
                               (adopt-windows wm)))
             (warnings (mapcar #'second (calls-named :warning requests))))
        (is (= 1 (length warnings)) "the warnings were ~S" warnings)
        (is (and (search "notes" (first warnings))
                 (search "web" (first warnings)))
            "the warning names neither the window nor the claim: ~S" warnings))
      (is (equal full (window-attributes window))
          "the refused merge changed the record")
      (is (cell-holds-window-p (context-cell web) window)
          "the window was not placed"))))

;;; Settlement

(test a-placement-whose-greet-fails-does-not-settle-and-settles-on-the-retry
  (let* ((wm (claim-wm))
         (ran '()))
    (orrery.wm::add-window-claim :notes (app-id-p "notes") (current-context wm)
                                 :callback (lambda (window) (push window ran))
                                 :lifetime 100 :wm wm)
    (let ((window (arriving-window wm "notes")))
      (adopt-windows wm :signals '(:set-tiled))
      (is (null ran) "the claim settled before its window was greeted")
      (is-true (orrery.wm::window-claim-pending-p :notes wm)
               "the claim is not pending while its adoption retries")
      (adopt-windows wm)
      (is (equal (list window) ran) "the callback ran ~D times" (length ran))
      (is-false (orrery.wm::window-claim-pending-p :notes wm)
                "the settled claim is still pending"))))

(defun claim-bound-outside-contexts (wm callback)
  "Claim in WM a window that the claim is bound to, adopted and in no context;
return the window. CALLBACK is the claim's."
  (let ((claim (orrery.wm::add-window-claim
                :notes (app-id-p "notes") (current-context wm)
                :callback callback :lifetime 100 :wm wm))
        (window (arriving-window wm "notes")))
    (setf (orrery.wm::window-claim-window claim) window
          (orrery.wm::window-new-p window) nil)
    window))

(test a-bound-claim-waits-until-its-window-is-in-a-context
  (let* ((wm (claim-wm))
         (ran '())
         (window (claim-bound-outside-contexts
                  wm (lambda (window) (push window ran)))))
    (adopt-windows wm)
    (is (null ran) "a claim settled for a window in no context")
    (is-true (orrery.wm::window-claim-pending-p :notes wm)
             "a claim stopped being pending before it could settle")
    (attach-to-context wm (wm-seat wm) (list window) (current-context wm))
    (adopt-windows wm)
    (is (equal (list window) ran) "the callback ran ~D times" (length ran))
    (is-false (orrery.wm::window-claim-pending-p :notes wm)
              "the settled claim is still pending")))

(test a-bound-claim-whose-window-closed-in-no-context-is-swept
  (let* ((wm (claim-wm))
         (ran '())
         (window (claim-bound-outside-contexts
                  wm (lambda (window) (push window ran)))))
    (setf (window-closed-p window) t)
    (is-false (orrery.wm::window-claim-pending-p :notes wm)
              "a claim bound to a closed window is still pending")
    (adopt-windows wm)
    (is (null (orrery.wm::wm-window-claims wm))
        "the dead claim is still one of the WM's claims")
    (is (null ran) "a callback ran for a closed window")))

;;; Holds: which claims hold a new window, for how long, and what becomes of it

(test hold-outcome-checks-closing-then-placing-then-binding-then-the-deadline
  ;; (NOW the-inputs outcome), against a deadline of 100.
  (loop for (now inputs expected)
          in '((50 (:closed-p t :holding-p t) :drop)
               (50 (:placed-p t :holding-p t) :drop)
               (50 (:bound-claim :claim-a :holding-p t) (:claim :claim-a))
               (100 (:holding-p t) :release)
               (150 (:holding-p t) :release)
               (50 () :release)
               (99 (:holding-p t) :keep)
               ;; the order of the checks
               (150 (:closed-p t :bound-claim :claim-a) :drop)
               (150 (:placed-p t :bound-claim :claim-a) :drop)
               (150 (:bound-claim :claim-a) (:claim :claim-a)))
        for outcome = (apply #'orrery.wm::hold-outcome 100 now inputs)
        do (is (equal expected outcome)
               "at ~D with ~S: ~S, not ~S" now inputs outcome expected)))

(defun seconds-of-time (n)
  "N seconds in internal time units, for times stated by a test."
  (* n internal-time-units-per-second))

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

(test a-claim-holds-a-window-only-while-its-token-could-still-take-it
  (let* ((wm (claim-wm))
         (window (arriving-window wm "Foot"))
         (now (get-internal-real-time)))
    (flet ((holds-p (at &rest arguments)
             (let ((claim (apply #'held-window-claim wm :notes arguments)))
               (equal (list claim) (orrery.wm::holding-claims wm window at)))))
      (is-true (holds-p now) "a live claim with a token holds no window")
      (is-false (holds-p now :token nil) "a claim with no token holds")
      (is-false (holds-p now :token-expiry nil)
                "a claim whose token has no expiry holds")
      (is-false (holds-p now :token-expiry now)
                "a claim whose token river no longer accepts holds")
      (is-false (holds-p (+ now (seconds-of-time 50)) :lifetime 10)
                "an expired claim holds")
      (is-true (holds-p now :hold-app-ids '("term" "foot"))
               "a hint naming the window's app does not hold it")
      (is-false (holds-p now :hold-app-ids '("term"))
                "a hint naming another app holds the window"))))

(test a-claim-that-is-bound-or-has-lost-its-context-holds-no-window
  (let* ((wm (claim-wm))
         (window (arriving-window wm "foot"))
         (now (get-internal-real-time))
         (gone (find-context wm "web"))
         (bound (held-window-claim wm :bound))
         (orphaned (held-window-claim wm :orphaned))
         (live (held-window-claim wm :live)))
    (remove-context wm gone)
    (setf (orrery.wm::window-claim-window bound) (arriving-window wm "notes"))
    (setf (orrery.wm::wm-window-claims wm)
          (list bound
                (orrery.wm::make-window-claim
                 :key :gone :context gone
                 :token "token" :deadline (orrery.wm::window-claim-deadline orphaned)
                 :token-expiry (orrery.wm::window-claim-token-expiry orphaned))
                live))
    (is (equal (list live) (orrery.wm::holding-claims wm window now))
        "not the live claim alone holds the window")))

(test a-hold-lasts-the-wait-and-no-longer-than-a-holding-claim-could-take-it
  ;; (wait claims' (deadline token-expiry) hold's deadline), in seconds, from 10.
  (loop for (wait ends expected)
          in '((2 ((100 100)) 12)
               (2 ((11 100)) 11)
               (2 ((100 11)) 11)
               (5 ((11 100) (100 13)) 13)
               (2 ((11 100) (100 100)) 12)
               (1/2 ((100 100)) 21/2))
        for claims = (loop for (deadline expiry) in ends
                           collect (orrery.wm::make-window-claim
                                    :deadline (seconds-of-time deadline)
                                    :token-expiry (seconds-of-time expiry)))
        for deadline = (orrery.wm::hold-deadline (seconds-of-time 10) wait claims)
        do (is (= (seconds-of-time expected) deadline)
               "waiting ~A for claims ending ~S: ~A, not ~A" wait ends
               (/ deadline internal-time-units-per-second) expected)))

(test a-hold-is-exact-however-long-the-clock-has-run
  ;; A float wait, as shipped, must not make a float of the time it starts at.
  (let* ((now (+ (seconds-of-time (* 30 24 3600)) 100001))
         (claim (orrery.wm::make-window-claim
                 :deadline (+ now (seconds-of-time 10))
                 :token-expiry (+ now (seconds-of-time 10))))
         (deadline (orrery.wm::hold-deadline now 0.5 (list claim))))
    (is (= (+ now (seconds-of-time 1/2)) deadline)
        "half a second from ~D is ~D" now deadline)))

(test pending-hold-p-is-true-only-of-a-listed-open-window-in-no-context
  (let* ((wm (claim-wm))
         (window (arriving-window wm "foot")))
    (is-false (orrery.wm::pending-hold-p wm window)
              "a window with no entry is pending a hold")
    (setf (orrery.wm::wm-holds wm) (list (cons window 0)))
    (is-true (orrery.wm::pending-hold-p wm window)
             "a listed orphan is not pending a hold")
    (setf (window-closed-p window) t)
    (is-false (orrery.wm::pending-hold-p wm window)
              "a closed window is pending a hold")
    (setf (window-closed-p window) nil
          (orrery.wm::window-new-p window) nil) ; only an adopted window attaches
    (attach-to-context wm (wm-seat wm) (list window) (current-context wm))
    (is-false (orrery.wm::pending-hold-p wm window)
              "a window a context holds is pending a hold")))

(test dropping-every-claim-drops-every-hold-and-activation
  (let* ((wm (claim-wm))
         (window (arriving-window wm "foot")))
    (setf (orrery.wm::wm-holds wm) (list (cons window 0)))
    (send-activation wm window)
    (orrery.wm::drop-window-claims wm)
    (is-false (orrery.wm::pending-hold-p wm window)
              "a hold outlived the claims")
    (is (null (orrery.wm::wm-activations wm))
        "an activation outlived the claims")))

;;; Held windows: waiting through adoption, and release. The wait is bound by
;;; each test (STD-001), times are stated (STD-004), and the adoption fixtures
;;; record the wake's timer instead of arming it.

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

(defun placed-in-p (context window)
  (cell-holds-window-p (context-cell context) window))

(defun minimised-in-p (context window)
  (and (member window (cell-suppressed-windows (context-cell context))) t))

(defun timer-delays (requests)
  "The delay of each wake REQUESTS armed."
  (mapcar #'third (calls-named :arm-timer requests)))

(defmacro with-failing-placement ((&key (call 1)) &body body)
  "Run BODY with the CALLth placement into a context signalling."
  `(with-fault ('orrery.wm::place-in-context :call ,call :at :before)
     ,@body))

(test a-window-no-claim-accepts-waits-as-a-hidden-unfocused-orphan
  (with-held-window (wm window now requests) ()
    (is-true (waiting-p wm window) "the window does not wait")
    (is (member window (orrery.wm::orphans wm)) "a held window is not an orphan")
    (is (not (eq window (primary-focus wm))) "a held window took the focus")
    (is (= 1 (length (calls-named :set-tiled (window-requests window requests))))
        "the held window was not greeted: ~S" requests)
    (is (member (window-proxy window) (first-proposals (arranged wm)))
        "the held window was not proposed 0 x 0")
    (is-true (hidden-p (rendered wm) window) "the held window is not hidden")
    (destructuring-bind (&optional delay &rest more) (timer-delays requests)
      (is (null more) "one hold armed more than one wake")
      (is (and delay (< 9 delay) (<= delay 10))
          "the wake is ~A s away, not the wait" delay))))

(test a-held-window-is-placed-as-any-window-once-its-deadline-passes
  (with-held-window (wm window now) ()
    (adopt-at wm now 9)
    (is-true (waiting-p wm window) "the hold ended before its deadline")
    (adopt-at wm now 10)
    (is (placed-in-p (current-context wm) window)
        "the released window is not in the current context")
    (is (eq window (primary-focus wm)) "the released window has not the focus")
    (is (null (orrery.wm::wm-holds wm)) "the entry outlived the release")
    (is-true (orrery.wm::window-claim-pending-p :notes wm)
             "the claim that waited is no longer pending")))

(test a-hold-ends-when-no-claim-is-left-that-could-take-the-window
  (flet ((waits-at (seconds wm window now)
           (adopt-at wm now seconds)
           (waiting-p wm window)))
    (with-held-window (wm window now) (:lifetime 3)
      (is-true (waits-at 2 wm window now) "a lone claim's hold ended early")
      (is-false (waits-at 4 wm window now)
                "a hold outlasted its only claim's effective end"))
    (with-held-window (wm window now) ()
      (orrery.wm::remove-window-claim :notes wm)
      (is-false (waits-at 1 wm window now) "a hold outlived every claim"))
    (with-claim-wm (wm now)
      (let ((web (find-context wm "web")))
        (held-window-claim wm :short :lifetime 3)
        (held-window-claim wm :long :context web)
        (let* ((window (arriving-window wm "foot"))
               (requests (adopt-at wm now)))
          (is (= 1 (length (orrery.wm::wm-holds wm)))
              "two claims did not hold the window once")
          (is (= 1 (length (timer-delays requests))) "two claims armed two wakes")
          (is-true (waits-at 4 wm window now)
                   "one claim's early end cut short a hold another justifies")
          (remove-context wm web)
          (is-false (waits-at 5 wm window now)
                    "a claim whose context went still held the window")
          (is (placed-in-p (current-context wm) window)
              "the window was not placed normally"))))))

(test a-claim-made-after-a-hold-started-does-not-extend-it
  (with-held-window (wm window now) (:lifetime 3)
    (held-window-claim wm :later)
    (adopt-at wm now 4)
    (is-false (waiting-p wm window) "a later claim extended the hold")))

(test an-app-id-hint-narrows-which-windows-wait-and-not-which-the-claim-takes
  (with-held-window (wm window now) (:hold-app-ids '("term"))
    (is-false (waiting-p wm window) "a window of no hinted app waits"))
  (with-held-window (wm window now) (:hold-app-ids '("foot"))
    (is-true (waiting-p wm window) "a window of a hinted app does not wait")
    (let ((claim (orrery.wm::window-claim-by-key :notes wm)))
      (is (null (orrery.wm::window-claim-window claim))
          "the hint let the claim take a window its predicate refuses"))))

(test a-second-window-a-claim-accepts-is-placed-as-usual
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web)
      (let ((first (arriving-window wm "notes"))
            (second (arriving-window wm "notes")))
        (adopt-at wm now)
        (is (placed-in-p web first) "the claim did not take the first window")
        (is (placed-in-p (current-context wm) second)
            "the second window was not placed as usual")))))

(test a-hold-whose-greet-fails-leaves-no-entry-and-the-retry-holds-once
  ;; GREET-WINDOW's first request fails, before HOLD-WINDOW is reached.
  (with-claim-wm (wm now)
    (held-window-claim wm :notes)
    (let* ((window (arriving-window wm "foot"))
           (failed (adopt-at wm now 0 :signals '((:set-tiled 1)))))
      (is (null (orrery.wm::wm-holds wm)) "a hold began before the greet")
      (is (null (timer-delays failed)) "a wake was armed before the greet")
      (let ((retried (adopt-at wm now)))
        (is (= 1 (length (orrery.wm::wm-holds wm))) "the retry did not hold once")
        (is (= 1 (length (timer-delays retried))) "the retry armed ~S" retried))
      (is-true (waiting-p wm window) "the retried window does not wait"))))

(test a-window-whose-wake-cannot-be-armed-is-placed-at-once
  ;; A MAKE-TIMER or SCHEDULE-TIMER that fails must not leave a window waiting
  ;; with nothing to release it.
  (with-claim-wm (wm now)
    (held-window-claim wm :notes)
    (let ((window (arriving-window wm "foot")))
      (act-on-minimise wm window)
      (let ((requests (adopt-at wm now 0 :signals '(:arm-timer))))
        (is (warning-names-p requests "cannot wait") "~S" requests))
      (is (placed-in-p (current-context wm) window) "the window was not placed")
      (is (null (orrery.wm::wm-holds wm)) "an entry exists without its wake")
      (is-true (minimised-in-p (current-context wm) window)
               "the request to be minimised was not honoured")
      (is-false (orrery.wm::window-minimize-requested-p window)
                "the request to be minimised was kept"))))

(test a-release-whose-placement-fails-keeps-the-entry-for-the-next-sequence
  (with-held-window (wm window now) ()
    (with-failing-placement ()
      (is (calls-named :error (adopt-at wm now 10)) "fixture: no placement failed"))
    (is-true (waiting-p wm window) "a failed release dropped the entry")
    (adopt-at wm now 11)
    (is (placed-in-p (current-context wm) window)
        "the next sequence did not place the window")))

(test a-held-window-asking-to-be-minimised-is-released-minimised
  (dolist (when-asked '(:before :during))
    (with-claim-wm (wm now)
      (held-window-claim wm :notes)
      (let ((focused (primary-focus wm))
            (window (arriving-window wm "foot")))
        (when (eq when-asked :before)
          (act-on-minimise wm window))
        (adopt-at wm now)
        (when (eq when-asked :during)
          (act-on-minimise wm window))
        (is-true (orrery.wm::window-minimize-requested-p window)
                 "asked ~A the hold: the request was lost" when-asked)
        (adopt-at wm now 10)
        (is-true (minimised-in-p (current-context wm) window)
                 "asked ~A the hold: released unminimised" when-asked)
        (is (eq focused (primary-focus wm))
            "asked ~A the hold: the minimised window took the focus" when-asked)
        (is-false (orrery.wm::window-minimize-requested-p window)
                  "asked ~A the hold: the request outlived the release"
                  when-asked)))))

(test the-wake-asks-for-the-sequence-that-releases-the-window
  (with-held-window (wm window now requests) ()
    (let* ((wake (second (first (calls-named :arm-timer requests))))
           (asked (requests-sent
                   '((:send-manage-request . orrery.wm::send-manage-request))
                   wake)))
      (is (equal (list (list :send-manage-request wm)) asked)
          "the wake did ~S" asked)
      (is (equal '(:contained)
                 (mapcar #'first
                         (remove :send-manage-request
                                 (requests-sent
                                  '((:send-manage-request
                                     . orrery.wm::send-manage-request))
                                  wake :signals '(:send-manage-request))
                                 :key #'first)))
          "a failing wake was not contained"))
    (adopt-at wm now 10)
    (is (placed-in-p (current-context wm) window)
        "the wake's sequence did not release the window")))

(test a-deadline-already-passed-still-arms-a-short-wake
  (with-claim-wm (wm now)
    (held-window-claim wm :notes)
    (arriving-window wm "foot")
    (is (equal '(0.001) (timer-delays (adopt-at wm now -1000)))
        "a passed deadline did not arm the shortest wake")))

(test a-held-window-is-reached-by-its-id-and-its-attributes
  (with-held-window (wm window now) ()
    (setf (window-attributes window) (list (cons "project" "held")))
    (dolist (designator '("@h" "project=held"))
      (let ((outcome (window-argument wm designator)))
        (is (eq window (second outcome))
            "~S did not reach the held window: ~S" designator outcome)))
    (is (equal (list window) (windows-with-attribute "project" "held" :wm wm))
        "the held window is not listed by its attribute")))

(test a-held-window-a-command-attaches-or-river-closes-is-dropped
  (with-held-window (wm window now) ()
    (attach-to-context wm (wm-seat wm) (list window) (find-context wm "web"))
    (adopt-at wm now 1)
    (is (null (orrery.wm::wm-holds wm)) "an attached window is still listed")
    (is (not (placed-in-p (current-context wm) window))
        "an attached window was placed again")
    (let ((other (arriving-window wm "notes")))
      (adopt-at wm now 2)
      (is (placed-in-p (current-context wm) other)
          "the unbound claim did not take a later window")
      (is (null (orrery.wm::wm-window-claims wm))
          "the claim that took the later window did not settle")))
  (with-held-window (wm window now) ()
    (act-on-minimise wm window)
    (setf (window-closed-p window) t)
    (adopt-at wm now 1)
    (is (null (orrery.wm::wm-holds wm)) "a closed window is still listed")
    (is-false (orrery.wm::window-minimize-requested-p window)
              "a dropped hold kept the request to be minimised")))

;;; A held window that has sent its claim's token. SETTLE-ADOPTED-CLAIMS runs as
;;; each adoption ends.

(defmacro with-activated-held-window ((wm window now ran) &body body)
  "WITH-HELD-WINDOW for a claim of the context \"web\", whose token WINDOW has
then sent. RAN collects, for each call of its callback, the window and whether it
was still waiting then."
  `(let ((,ran '()))
     (with-held-window (,wm ,window ,now)
         (:context (find-context ,wm "web")
          :callback (lambda (window)
                      (push (list window (waiting-p ,wm window)) ,ran)))
       (send-activation ,wm ,window)
       ,@body)))

(test a-held-window-that-sends-its-token-is-admitted-by-its-claim-and-settles
  (with-activated-held-window (wm window now ran)
    ;; past the deadline: the token processed in the same sequence still wins
    (adopt-at wm now 10)
    (is (placed-in-p (find-context wm "web") window)
        "the window is not in its claim's context")
    (is (equal (list (list window nil)) ran)
        "the callback did not run once, after the hold ended: ~S" ran)
    (is (null (orrery.wm::wm-holds wm)) "the entry outlived the admission")))

(test a-token-release-whose-placement-fails-does-not-settle-and-settles-on-the-retry
  (with-activated-held-window (wm window now ran)
    (with-failing-placement ()
      (is (calls-named :error (adopt-at wm now 1)) "fixture: no placement failed"))
    (is (null ran) "a claim settled for a placement that failed")
    (is-true (waiting-p wm window) "a failed admission dropped the entry")
    (is-true (orrery.wm::window-claim-pending-p :notes wm)
             "a bound claim stopped being pending before it settled")
    (adopt-at wm now 2)
    (is (placed-in-p (find-context wm "web") window) "the retry did not admit")
    (is (= 1 (length ran)) "the callback ran ~D times" (length ran))))

(test a-bound-window-a-command-attached-is-dropped-with-its-claim
  ;; The first held window's placement fails after the second sent its token, so
  ;; settlement runs while the attached second window still has its entry.
  (let ((ran '()))
    (with-claim-wm (wm now)
      (held-window-claim wm :notes :callback (lambda (window) (push window ran)))
      (let ((failing (arriving-window wm "foot"))
            (attached (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm attached)
        (with-failing-placement ()
          (is (calls-named :error (adopt-at wm now 10))
              "fixture: no placement failed"))
        (attach-to-context wm (wm-seat wm) (list attached) (find-context wm "web"))
        (held-window-claim wm :other)
        (with-failing-placement ()
          (is (calls-named :error (adopt-at wm now 10))
              "fixture: no placement failed"))
        (is (null ran) "a claim settled for a window it did not place")
        (is-true (orrery.wm::window-claim-pending-p :notes wm)
                 "a claim with a hold entry stopped being pending")
        (adopt-at wm now 11)
        (is (null ran) "a dropped claim's callback ran")
        (is (null (orrery.wm::window-claim-by-key :notes wm))
            "the claim outlived the dropped window")
        (is (placed-in-p (current-context wm) failing)
            "the other held window was not released")))))

(test a-bound-held-window-that-closes-is-swept-with-its-claim-without-the-callback
  (with-activated-held-window (wm window now ran)
    (with-failing-placement ()
      (is (calls-named :error (adopt-at wm now 1)) "fixture: no placement failed"))
    (setf (window-closed-p window) t)
    (adopt-at wm now 2)
    (is (null ran) "a callback ran for a closed window")
    (is (null (orrery.wm::wm-holds wm)) "the entry outlived the window")
    (is (null (orrery.wm::window-claim-by-key :notes wm))
        "the claim outlived the window")))

(test a-second-held-window-is-tagged-when-the-first-placement-signals
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :first :context web :token "a")
      (held-window-claim wm :second :context web :token "b"
                                    :attributes '(("role" . "second")))
      (let ((first (arriving-window wm "foot"))
            (second (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm first "a")
        (send-activation wm second "b")
        (with-failing-placement ()
          (is (calls-named :error (adopt-at wm now 1))
              "fixture: no placement failed"))
        (adopt-at wm now 2)
        (is (placed-in-p web first) "the first window was not placed on the retry")
        (is (placed-in-p web second) "the second window lost its token")
        (is (equal '(("role" . "second")) (window-attributes second))
            "the second window went untagged: ~S" (window-attributes second))))))

;;; The bind pass: RELEASE-HELD-WINDOWS takes what WINDOW-ACTIVATION-REQUESTED
;;; recorded, by token.

(test an-activation-binds-the-claim-whose-token-its-held-window-sent
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web"))
          (pad (find-context wm "pad")))
      (held-window-claim wm :first :context web :token "a")
      (held-window-claim wm :second :context pad :token "b")
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window "b")
        (adopt-at wm now 1)
        (is (placed-in-p pad window) "the token's claim did not take the window")
        (is-true (orrery.wm::window-claim-pending-p :first wm)
                 "a claim of another token was taken")))))

(test a-wrong-or-foreign-token-changes-nothing
  (with-held-window (wm window now) ()
    (send-activation wm window "foreign")
    (adopt-at wm now 1)
    (is-true (waiting-p wm window) "a foreign token ended the hold")
    (is (null (orrery.wm::window-claim-window
               (orrery.wm::window-claim-by-key :notes wm)))
        "a foreign token bound the claim")))

(test one-token-takes-one-window
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web)
      (let ((first (arriving-window wm "foot"))
            (second (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm first)
        (send-activation wm second)
        (adopt-at wm now 1)
        (is (placed-in-p web first) "the first sender was not admitted")
        (is (not (placed-in-p web second)) "a bound claim took a second window")))))

(test two-activations-with-valid-tokens-for-one-window-bind-only-the-first-claim
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :first :context web :token "a")
      (held-window-claim wm :second :token "b")
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window "a")
        (send-activation wm window "b")
        (with-failing-placement ()
          (adopt-at wm now 1))
        (is (null (orrery.wm::window-claim-window
                   (orrery.wm::window-claim-by-key :second wm)))
            "the second token's claim was bound too")
        (adopt-at wm now 2)
        (is (placed-in-p web window) "the first token's claim did not take it")))))

(test every-activation-is-dropped-by-the-release-step-matched-or-not
  (with-held-window (wm window now) ()
    (send-activation wm window)
    (send-activation wm window "foreign")
    (send-activation wm (arriving-window wm "notes"))
    (adopt-at wm now 1)
    (is (null (orrery.wm::wm-activations wm))
        "activations survived the release step: ~S"
        (orrery.wm::wm-activations wm))))

(test a-window-attached-or-closed-since-its-activation-binds-no-claim
  (dolist (fate '(:attached :closed))
    (with-activated-held-window (wm window now ran)
      (if (eq fate :attached)
          (attach-to-context wm (wm-seat wm) (list window) (current-context wm))
          (setf (window-closed-p window) t))
      (adopt-at wm now 1)
      (is (null ran) "~A: the claim settled" fate)
      (let ((claim (orrery.wm::window-claim-by-key :notes wm)))
        (is (and claim (null (orrery.wm::window-claim-window claim)))
            "~A: the claim was bound or dropped" fate)))))

(test an-activation-processed-after-the-token-expired-locally-still-binds
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web
                                   :token-expiry (+ now (seconds-of-time 1)))
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window)
        (adopt-at wm now 5)
        (is (placed-in-p web window) "a live claim lost its token to the clock")))))

(test a-claim-that-expired-before-the-sequence-has-lost-its-token
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web :lifetime 3)
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window)
        (adopt-at wm now 5)
        (is (placed-in-p (current-context wm) window)
            "an expired claim's token still counted")))))

(test a-late-or-duplicate-activation-after-release-changes-nothing
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :late :context web :token "a")
      (held-window-claim wm :twice :context (find-context wm "pad") :token "b")
      (let ((late (arriving-window wm "foot")))
        (adopt-at wm now)
        (adopt-at wm now 10)
        (send-activation wm late "a")
        (adopt-at wm now 11)
        (is (placed-in-p (current-context wm) late) "the late window moved")
        (is (not (placed-in-p web late)) "a late token tagged the window")
        (is-true (orrery.wm::window-claim-pending-p :late wm)
                 "a late token used up its claim"))
      (let ((twice (arriving-window wm "foot")))
        (adopt-at wm now 11)
        (send-activation wm twice "b")
        (adopt-at wm now 12)
        (held-window-claim wm :again :context web :token "b")
        (send-activation wm twice "b")
        (adopt-at wm now 13)
        (is (not (placed-in-p web twice)) "a duplicate moved the released window")))))

(test a-claim-made-after-a-hold-started-takes-the-window-by-its-token
  (with-held-window (wm window now) ()
    (let ((web (find-context wm "web")))
      (held-window-claim wm :later :context web :token "later")
      (send-activation wm window "later")
      (adopt-at wm now 1)
      (is (placed-in-p web window) "the later claim did not take the window"))))

(test releasing-one-held-window-leaves-the-other-waiting
  (dolist (sender '(:first :second))
    (with-claim-wm (wm now)
      (held-window-claim wm :a :context (find-context wm "web") :token "a")
      (held-window-claim wm :b :token "b")
      (let* ((first (arriving-window wm "foot"))
             (second (arriving-window wm "foot"))
             (sent (if (eq sender :first) first second))
             (left (if (eq sender :first) second first)))
        (adopt-at wm now)
        (send-activation wm sent "a")
        (adopt-at wm now 1)
        (is-true (waiting-p wm left)
                 "the ~A window's release ended the other's hold" sender)
        (adopt-at wm now 10)
        (is (placed-in-p (current-context wm) left)
            "after the ~A window's release the other was not placed" sender)))))

(test a-bound-claim-does-not-expire-before-its-placement-is-retried
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web :lifetime 3)
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window)
        (with-failing-placement ()
          (is (calls-named :error (adopt-at wm now 1))
              "fixture: no placement failed"))
        (adopt-at wm now 5)
        (is (placed-in-p web window)
            "the retry past the claim's deadline lost the claim")))))

(test a-bound-window-whose-claims-context-goes-before-the-retry-is-released
  (with-claim-wm (wm now)
    (let ((web (find-context wm "web")))
      (held-window-claim wm :notes :context web)
      (let ((window (arriving-window wm "foot")))
        (adopt-at wm now)
        (send-activation wm window)
        (with-failing-placement ()
          (is (calls-named :error (adopt-at wm now 1))
              "fixture: no placement failed"))
        (remove-context wm web)
        (adopt-at wm now 10)
        (is (placed-in-p (current-context wm) window)
            "the window was not released to the current context")))))

(test a-held-windows-token-outranks-a-new-window-the-claim-would-accept
  (with-held-window (wm window now) (:context (find-context wm "web"))
    (send-activation wm window)
    (let ((new (arriving-window wm "notes")))
      (adopt-at wm now 1)
      (is (placed-in-p (find-context wm "web") window)
          "the token's window lost its claim")
      (is (not (placed-in-p (find-context wm "web") new))
          "the new window took the claim"))))

;;; A token release: ADMIT-CLAIMED-WINDOW places a window that was held.

(test a-token-release-takes-the-focus-only-in-the-current-context
  (dolist (name '(nil "web"))
    (with-claim-wm (wm now)
      (let ((context (if name (find-context wm name) (current-context wm)))
            (focused (primary-focus wm)))
        (held-window-claim wm :notes :context context)
        (let ((window (arriving-window wm "foot")))
          (adopt-at wm now)
          (send-activation wm window)
          (adopt-at wm now 1)
          (is (placed-in-p context window) "~S: not in the claim's context" name)
          (is (eq (if name focused window) (primary-focus wm))
              "~S: the focus is wrong" name))))))

(test a-token-release-tags-the-window-before-it-is-placed
  (with-held-window (wm window now)
      (:attributes '(("role" . "editor") ("gone")))
    (setf (window-attributes window) (list (cons "gone" "yet")))
    (send-activation wm window)
    (let ((seen '()))
      (call-with-definitions
       (list (cons 'orrery.wm::place-in-context
                   (lambda (place &rest arguments)
                     (push (window-attributes window) seen)
                     (apply place arguments))))
       (lambda () (adopt-at wm now 1))
       :wrapping t)
      (is (equal '((("role" . "editor"))) seen)
          "the placement saw ~S, not the patch written and its key deleted" seen))))

(test a-window-minimised-before-or-during-its-hold-is-placed-minimised-by-its-token
  (dolist (when-asked '(:before :during))
    (with-claim-wm (wm now)
      (held-window-claim wm :notes)
      (let ((focused (primary-focus wm))
            (window (arriving-window wm "foot")))
        (when (eq when-asked :before)
          (act-on-minimise wm window))
        (adopt-at wm now)
        (when (eq when-asked :during)
          (act-on-minimise wm window))
        (send-activation wm window)
        (adopt-at wm now 1)
        (is-true (minimised-in-p (current-context wm) window)
                 "asked ~A the hold: released unminimised" when-asked)
        (is (eq focused (primary-focus wm))
            "asked ~A the hold: the minimised window took the focus" when-asked)))))

(test a-held-window-filled-through-its-@ID-is-released-on-time-untagged
  (with-held-window (wm window now) (:attributes '(("role" . "editor")))
    (let ((full (format nil "{~{\"k~2,'0D\":\"v\"~^,~}}"
                        (loop for i below +max-attribute-keys+ collect i))))
      (perform-command wm #'set-window-attributes
                       (second (window-argument wm "@h"))
                       (parse-attributes full)))
    (send-activation wm window)
    (let ((requests (adopt-at wm now 1)))
      (is (placed-in-p (current-context wm) window) "the window was not placed")
      (is (= +max-attribute-keys+ (length (window-attributes window)))
          "the refused merge changed the record")
      (is (= 1 (length (calls-named :warning requests)))
          "not one warning: ~S" (calls-named :warning requests)))))

(test release-held-windows-binds-no-abandoned-claim
  ;; Without the sweep that precedes it in an adoption, the bind pass still
  ;; refuses a claim that has expired.
  (with-held-window (wm window now) (:lifetime 3)
    (send-activation wm window)
    (orrery.wm::release-held-windows wm (+ now (seconds-of-time 5)))
    (is (null (orrery.wm::window-claim-window
               (orrery.wm::window-claim-by-key :notes wm)))
        "an expired claim was bound")))

;;; The seam: river's event only records.

(test river-activation-manager-v1-activation-requested-appends-to-wm-activations
  (let* ((wm (claim-wm))
         (*wm* wm)
         (proxy (make-instance 'activation:river-activation-manager-v1))
         (first (arriving-window wm "foot"))
         (second (arriving-window wm "foot")))
    (flet ((requested (window token)
             (activation:river-activation-manager-v1-activation-requested
              proxy (window-proxy window) token)))
      (requested first "a")
      (requested second "b")
      (is (equal (list (cons first "a") (cons second "b"))
                 (orrery.wm::wm-activations wm))
          "the method recorded ~S" (orrery.wm::wm-activations wm))
      (setf (orrery.wm::wm-activations wm) '())
      ;; after the sequence's release step, so the record is left for the next
      (with-steps-before ((orrery.wm::settle-adopted-claims (&rest arguments)
                            (declare (ignore arguments))
                            (requested first "c")))
        (manage-sent wm))
      (is (equal (list (cons first "c")) (orrery.wm::wm-activations wm))
          "during a manage sequence the method recorded ~S"
          (orrery.wm::wm-activations wm)))))

;;; Minting a token.

(defun offering-activation (wm)
  "WM with the activation global bound, and the display SEND flushes."
  (setf (slot-value wm 'orrery.wm::activation-manager) :activation-manager
        (slot-value wm 'orrery.wm::display) :display)
  wm)

(defun mint-sent (wm &key results)
  "Mint a token of WM: (values what it answered, as a list, what it sent)."
  (let ((answers '()))
    (let ((requests (requests-sent
                     *activation-requests*
                     (lambda ()
                       (setf answers (multiple-value-list
                                      (orrery.wm::mint-activation-token wm))))
                     :results results)))
      (values answers requests))))

(test mint-activation-token-answers-nil-without-the-global
  (multiple-value-bind (answers requests) (mint-sent (make-test-wm))
    (is (equal '(nil) answers) "answered ~S" answers)
    (is (null requests) "sent ~S" requests)))

(test mint-activation-token-answers-nil-once-the-wm-has-stopped
  (let ((wm (offering-activation (make-test-wm))))
    (close-gate (wm-gate wm))
    (multiple-value-bind (answers requests) (mint-sent wm)
      (is (equal '(nil) answers) "answered ~S" answers)
      (is (null requests) "sent ~S" requests))))

(test mint-activation-token-registers-the-token-with-an-expiry-read-before-the-send
  (let ((wm (offering-activation (make-test-wm)))
        (sent-at nil))
    (flet ((slowly (&rest arguments)
             (declare (ignore arguments))
             (sleep 0.01)))
      (multiple-value-bind (answers requests)
          (mint-sent wm :results (list (cons :add-token
                                             (lambda (&rest arguments)
                                               (setf sent-at (get-internal-real-time))
                                               (apply #'slowly arguments)))
                                       (cons :flush #'slowly)))
        (destructuring-bind (&optional token expiry) answers
          (is (equal (list (list :add-token :activation-manager token) '(:flush :display))
                     requests)
              "sent ~S for ~S" requests answers)
          (is (and expiry
                   (<= expiry
                       (+ sent-at (seconds-of-time
                                   orrery.wm::+activation-token-lifetime+)))
                   (< (- sent-at (seconds-of-time 1))
                      (- expiry (seconds-of-time
                                 orrery.wm::+activation-token-lifetime+))))
              "the expiry ~S is not +ACTIVATION-TOKEN-LIFETIME+ after a clock read ~
               before the send at ~S" expiry sent-at))))))

(test mint-activation-token-never-repeats-a-token
  (let ((wm (offering-activation (make-test-wm))))
    ;; Set once WM is built, so the ids it is built with take none of the script.
    (setf (slot-value wm 'orrery.wm::minter)
          (make-minter :generate (scripted-generator '("t1" "t1" "t2"))))
    (let ((first (first (mint-sent wm)))
          (second (first (mint-sent wm))))
      (is (and first second (not (equal first second)))
          "two mints answered ~S and ~S" first second))))
