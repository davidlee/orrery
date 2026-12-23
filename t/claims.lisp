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
