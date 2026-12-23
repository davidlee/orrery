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
  ;; The hold app ids have no behaviour to observe until windows are held, so
  ;; they are read from the claim.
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

(defun held-window-claim (wm key &rest arguments)
  "A claim in WM for the current context under KEY, accepting app id \"notes\",
with a token river accepts for 100 s unless ARGUMENTS, keywords of
ADD-WINDOW-CLAIM, say otherwise."
  (apply #'orrery.wm::add-window-claim
         key (app-id-p "notes") (current-context wm)
         (append arguments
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
         (bound (held-window-claim wm :bound))
         (orphaned (held-window-claim wm :orphaned))
         (live (held-window-claim wm :live)))
    (setf (orrery.wm::window-claim-window bound) (arriving-window wm "notes"))
    (setf (orrery.wm::wm-window-claims wm)
          (list bound
                (orrery.wm::make-window-claim
                 :key :gone :context (orrery.wm::make-window-claim)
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

(test dropping-every-claim-drops-every-hold
  (let* ((wm (claim-wm))
         (window (arriving-window wm "foot")))
    (setf (orrery.wm::wm-holds wm) (list (cons window 0)))
    (orrery.wm::drop-window-claims wm)
    (is-false (orrery.wm::pending-hold-p wm window)
              "a hold outlived the claims")))
