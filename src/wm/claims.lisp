(in-package #:orrery.wm)

;;; Window claims (SL-030, SL-052): a one-shot promise about one new window: the
;;; first a predicate accepts, or, while that window waits, the one that sends
;;; the claim's activation token. It goes to a named context, as a float when
;;; the claim has a box and placed normally when it has none, with the claim's
;;; attributes written first, and a callback runs once it is adopted. Claiming
;;; the window before it is placed keeps a pad's launch from disturbing the
;;; workspace (DEC-287), and the claim is generic, not pad-specific (DEC-453).
;;; Only this file writes WM-WINDOW-CLAIMS, WM-HOLDS and WM-ACTIVATIONS. See
;;; design § The claim, § Adoption with claims.

(defstruct window-claim
  "A pending admission of one new window."
  (key nil :read-only t)          ; identifies the claim; one claim per key
  (predicate nil :read-only t)    ; (window) -> true when the window is the one claimed
  (context nil :read-only t)      ; where the window goes (CLAIM-CELL)
  (box nil :read-only t)          ; a rect of fractions of the padded area: float the
                                  ; window there; NIL: place it normally
  (attributes nil :read-only t)   ; an attribute patch, written at match, or NIL
  (token nil :read-only t)        ; the activation token this claim's window may send,
                                  ; or NIL
  (token-expiry nil :read-only t) ; internal real time after which river no longer
                                  ; accepts TOKEN
  (hold-app-ids nil :read-only t) ; NIL, or app ids: hold only windows of these apps
  (callback nil :read-only t)     ; (window) -> anything, once, after adoption; or NIL
  (deadline nil :read-only t)     ; internal real time after which an unmatched claim
                                  ; expires
  (window nil)                    ; the window it matched, once matched
  (monitor nil))                  ; the monitor whose cell the window enters, or nil

(define-owned-slots window-claim
  :owned (window monitor))

(defun window-claim-by-key (key &optional (wm *wm*))
  "The claim of WM under KEY, compared with EQUAL, or NIL."
  (find key (wm-window-claims wm) :key #'window-claim-key :test #'equal))

(defun add-window-claim (key predicate context
                         &key monitor box attributes token token-expiry hold-app-ids
                              callback (lifetime 10) (wm *wm*))
  "Claim the next new window PREDICATE accepts for CONTEXT, replacing any claim
under KEY; it expires LIFETIME seconds from now if no window matches. With BOX,
\(x y width height) of fractions of the padded area, the window floats there, and
the claim stores it as the rect it becomes, as every writer of a window's
floating box does (F-1); with none it is placed normally. It enters CONTEXT's cell for
MONITOR, or with none its landing one (CLAIM-CELL). ATTRIBUTES,
an alist of key to a string, a list of strings, or NIL to delete the key, is
written to the window before it is placed. TOKEN, TOKEN-EXPIRY and HOLD-APP-IDS
are stored for holding windows. The claim keeps copies of ATTRIBUTES and
HOLD-APP-IDS, so the caller's later changes do not reach it. Signals, storing
nothing, when BOX-PROBLEM finds a problem with BOX, or ATTRIBUTES could not be
written to a fresh window (DEC-172; design § The claim, DEC-287). Returns the
claim."
  (let ((problem (box-problem box)))
    (when problem
      (error "orrery: a window claim's box needs four rationals with a positive ~
              width and height: ~A."
             problem)))
  (let ((problem (nth-value 1 (checked-merge-attributes nil attributes))))
    (when problem
      (error "orrery: a window claim's attributes cannot be written: ~A."
             problem)))
  (let ((claim (make-window-claim
                :key key :predicate predicate :context context :monitor monitor
                :box (and box (apply #'rect box))
                :attributes (copy-attribute-record attributes)
                :token token :token-expiry token-expiry
                :hold-app-ids (mapcar #'copy-seq hold-app-ids)
                :callback callback
                :deadline (deadline-after lifetime))))
    (setf (wm-window-claims wm)
          (append (remove key (wm-window-claims wm)
                          :key #'window-claim-key :test #'equal)
                  (list claim)))
    claim))

(defun remove-window-claim (key &optional (wm *wm*))
  "Drop the claim under KEY, if any (design § The claim)."
  (setf (wm-window-claims wm)
        (remove key (wm-window-claims wm) :key #'window-claim-key :test #'equal)))

(defun move-window-claim (key monitor &optional (wm *wm*))
  "Have the window of the claim of WM under KEY, if any, enter MONITOR's cell; the claim
keeps everything else."
  (alexandria:when-let (claim (window-claim-by-key key wm))
    (setf (window-claim-monitor claim) monitor)))

(defun claim-bound-to (wm window)
  "The claim of WM bound to WINDOW, or NIL."
  (find window (wm-window-claims wm) :key #'window-claim-window :test #'eq))

(defun drop-window-claims (wm)
  "Drop every claim of WM, and every hold and activation with them (design §
Install keeps every pad: a claim made during the startup hold is dropped with
the rest)."
  (setf (wm-window-claims wm) nil
        (wm-holds wm) nil
        (wm-activations wm) nil))

;;; The sweep: what an adoption drops before it places anything

(defun claim-expired-p (claim now)
  "True when CLAIM is unmatched and its deadline is before NOW."
  (and (null (window-claim-window claim))
       (< (window-claim-deadline claim) now)))

(defun stale-claim-p (wm claim)
  "True when CLAIM may not be honoured though its deadline has not passed: the
window it is bound to closed (RV-156 F-12), or its context is no longer one of
WM's (F-13)."
  (let ((window (window-claim-window claim)))
    (or (not (member (window-claim-context claim) (all-contexts wm) :test #'eq))
        (and window (window-closed-p window)))))

(defun claim-abandoned-p (wm claim now)
  "True when CLAIM may not be honoured in WM at NOW: expired or stale."
  (or (claim-expired-p claim now)
      (stale-claim-p wm claim)))

(defun hold-entry (wm window)
  "WINDOW's entry in WM's hold list, or NIL."
  (assoc window (wm-holds wm) :test #'eq))

(defun claim-settles-p (wm claim)
  "True when CLAIM's adoption is complete in WM, so it would settle: it is bound
to a window that a context holds, that is no longer new and that has no hold
entry (design § Settlement)."
  (let ((window (window-claim-window claim)))
    (and window
         (window-contexts wm window)
         (not (window-new-p window))
         (not (hold-entry wm window)))))

(defun window-claim-pending-p (key &optional (wm *wm*))
  "True when a claim under KEY waits for a window: not abandoned, and not one
that would settle (CLAIM-SETTLES-P). Reads the window's marks and contexts
itself, so the answer is right before the next sweep (design § Adoption with
claims, EX-5)."
  (let ((claim (window-claim-by-key key wm)))
    (and claim
         (not (claim-abandoned-p wm claim (get-internal-real-time)))
         (not (claim-settles-p wm claim)))))

(defun sweep-window-claims (wm now)
  "Drop every dead claim of WM: those CLAIM-ABANDONED-P answers true for, so a
key can launch again. Runs at the start of every adoption, whether or not a
window is new, so no dead claim outlives the sequence that could clear it
\(design § Adoption with claims). Returns the surviving claims."
  (setf (wm-window-claims wm)
        (remove-if (lambda (claim) (claim-abandoned-p wm claim now))
                   (wm-window-claims wm))))

;;; Activations: orrery registers a token of its own with river, which later
;;; tells which window sent it; the release step consumes what it told (SL-052
;;; design § Recording an activation).

(defun mint-activation-token (wm)
  "A new activation token, registered with river: (values TOKEN EXPIRY), EXPIRY
the internal real time until which river is sure to accept TOKEN, read from the
clock before the send. NIL when river offers no activation global, or WM has
stopped."
  (let ((manager (wm-activation-manager wm)))
    (when manager
      (let ((expiry (deadline-after +activation-token-lifetime+))
            (token (funcall (wm-minter wm))))
        (when (send wm (lambda ()
                         (river-activation-manager-v1-add-token manager token)))
          (values token expiry))))))

(defun window-activation-requested (wm window token)
  "Record that WINDOW asked to be activated with TOKEN, for WM's next release
step (BIND-ACTIVATIONS). May be called at any time: nothing is decided here."
  (setf (wm-activations wm)
        (append (wm-activations wm) (list (cons window token)))))

;;; Holds: a new window no claim accepts may wait, hidden and in no context, to
;;; be claimed by activation token (SL-052 design § Held windows). One that is to
;;; open as a float waits so for its client to choose a size (IMP-261): its deadline is
;;; :SIZE, no time, and each adoption tries to place it.

(defun pending-hold-p (wm window)
  "True when WINDOW of WM still waits: it has a hold entry, is open and is in no
context."
  (and (hold-entry wm window)
       (not (window-closed-p window))
       (not (window-contexts wm window))))

(defun holding-claim-p (wm claim window now)
  "True when CLAIM is a reason for WINDOW to wait at NOW: unmatched and not
abandoned, with a token river still accepts, and with no hint of app ids or one
naming WINDOW's app. The hint narrows only which windows wait, never which the
claim accepts."
  (let ((expiry (window-claim-token-expiry claim))
        (app-ids (window-claim-hold-app-ids claim)))
    (and (not (window-claim-window claim))
         (not (claim-abandoned-p wm claim now))
         (window-claim-token claim)
         expiry
         (< now expiry)
         (or (not app-ids) (window-of-app-p window app-ids)))))

(defun holding-claims (wm window now)
  "The claims of WM for which WINDOW would wait at NOW (HOLDING-CLAIM-P)."
  (remove-if-not (lambda (claim) (holding-claim-p wm claim window now))
                 (wm-window-claims wm)))

(defun hold-deadline (now wait claims)
  "The internal real time at which a wait starting at NOW ends: WAIT seconds on,
or sooner when by then none of CLAIMS, the holding claims and at least one, could
take the window. A claim ends at its deadline or its token's expiry, whichever is
first; the wait ends no later than the last of them (DEC-458)."
  (min (seconds-after now wait)
       (loop for claim in claims
             maximize (min (window-claim-deadline claim)
                           (window-claim-token-expiry claim)))))

(defun hold-outcome (deadline now &key closed-p placed-p bound-claim holding-p)
  "What becomes of a window waiting until DEADLINE, a time or :SIZE, at NOW: :DROP
when it closed or something else placed it; (:CLAIM CLAIM) when CLAIM is bound to
it, by an activation in this sequence or by one whose placement failed before;
:RELEASE when DEADLINE is no time or has passed, or no holding claim is left
\(HOLDING-P false); else :KEEP."
  (cond ((or closed-p placed-p) :drop)
        (bound-claim (list :claim bound-claim))
        ((not (and (realp deadline) (< now deadline) holding-p)) :release)
        (t :keep)))

(defun hold-window (wm window deadline)
  "Make WINDOW, new and in no context, wait until DEADLINE to be claimed: set
the wake (WAKE-AT), then enter it in WM's hold list, and return true. One that waits
for its :SIZE needs no wake set: its size is its wake (WINDOW-SIZED). When no wake
will come, so it might wait for ever, warn, place it at once as no claim's
\(PLACE-ADOPTED) and return NIL, unless it must wait for its size anyway."
  (let ((unwakeable-p (and (realp deadline) (not (wake-at wm deadline)))))
    (when unwakeable-p
      (warn "orrery: window ~A (~S) cannot wait for a window claim, so it ~
             is placed now: no wake service runs to end the wait."
            (window-id window) (window-label window)))
    (unless (and unwakeable-p (place-adopted wm window))
      (setf (wm-holds wm) (append (wm-holds wm) (list (cons window deadline))))
      t)))

(defun window-sized (wm window width height)
  "Record that WINDOW's client is WIDTH by HEIGHT. A waiting one (PENDING-HOLD-P) may be
placed now, so ask for a manage sequence: river follows a size with none."
  (setf (window-width window) width
        (window-height window) height)
  (when (pending-hold-p wm window)
    (note-actor wm :application)
    (send-manage-dirty wm)))

;;; Release: each adoption binds the activations river sent, then decides the
;;; waiting windows again

(defun claim-for-token (wm token now)
  "The oldest claim of WM that carries TOKEN and could take a window at NOW:
unmatched and not abandoned; or NIL. TOKEN's expiry is not tested: river
accepted the token it forwarded."
  (find-if (lambda (claim)
             (and (equal token (window-claim-token claim))
                  (not (window-claim-window claim))
                  (not (claim-abandoned-p wm claim now))))
           (wm-window-claims wm)))

(defun bind-activations (wm now)
  "Empty WM's activations, oldest first, binding the claim each token names to
its window at NOW, when the window still waits and no claim is bound to it yet.
Binding is a slot write, so a placement that signals later loses no token."
  (loop for (window . token) in (shiftf (wm-activations wm) '())
        when (and (pending-hold-p wm window)
                  (not (claim-bound-to wm window)))
          do (alexandria:when-let (claim (claim-for-token wm token now))
               (setf (window-claim-window claim) window))))

(defun release-held-window (wm window deadline now)
  "Do what HOLD-OUTCOME says of WINDOW, waiting until DEADLINE, at NOW. A window
that no longer waits leaves the hold list and its request to be minimised is
forgotten. With the wakes closed no claim holds it: nothing would end its wait. A
claim bound to a window that already has a context, or has closed, is removed
without its callback; that includes one whose own placement signalled after the
window reached its context. A placement that signals, or finds that WINDOW must wait
for its size (PLACE-ADOPTED), changes neither the list nor the claim."
  (let* ((claim (claim-bound-to wm window))
         (outcome (hold-outcome
                   deadline now
                   :closed-p (window-closed-p window)
                   :placed-p (and (window-contexts wm window) t)
                   :bound-claim claim
                   :holding-p (and (not (wakes-closed-p (wm-wakes wm)))
                                   (holding-claims wm window now)
                                   t))))
    (when (case outcome
            (:keep nil)
            (:drop (when claim
                     (remove-window-claim (window-claim-key claim) wm))
             t)
            (:release (place-adopted wm window))
            (t (admit-claimed-window wm (second outcome) window)))
      (setf (wm-holds wm) (remove window (wm-holds wm) :key #'car :test #'eq)
            (window-minimize-requested-p window) nil))))

(defun release-held-windows (wm now)
  "Bind WM's activations (BIND-ACTIVATIONS), then decide each window of its hold
list at NOW (RELEASE-HELD-WINDOW), oldest first. A placement that signals keeps
its entry, so the next adoption retries it."
  (bind-activations wm now)
  (loop for (window . deadline) in (wm-holds wm)
        do (release-held-window wm window deadline now)))

;;; Adoption: where a new window goes, the claim it takes, and what becomes of
;;; the claim

(defun window-claim-for (wm window)
  "The claim that adopts WINDOW: the one already bound to it, else the oldest
unmatched claim whose predicate accepts it, which this binds to WINDOW before
returning it, so a retried adoption finds the same claim and no other window
can use it (design § Adoption with claims). A predicate judges WINDOW: one that
signals an ERROR counts as no match and is reported to the sink (an interrupt
is not an opinion about a window, and passes). NIL when no claim names it."
  (or (claim-bound-to wm window)
      (let ((claim (find-if (lambda (claim)
                              (and (null (window-claim-window claim))
                                   (handler-case
                                       (funcall (window-claim-predicate claim) window)
                                     (error (condition)
                                       (report-contained
                                        :contained
                                        (format nil "the predicate of a window claim for ~S"
                                                (context-name (window-claim-context claim)))
                                        condition nil)
                                       nil))))
                            (wm-window-claims wm))))
        (when claim
          (setf (window-claim-window claim) window)
          claim))))

(defun tag-claimed-window (claim window)
  "Write CLAIM's attributes to WINDOW's record. A patch the record no longer has
room for is warned of, naming both, and the record is left as it was."
  (multiple-value-bind (attributes problem)
      (checked-merge-attributes (window-attributes window)
                                (window-claim-attributes claim))
    (if problem
        (warn "orrery: window ~A (~S) goes untagged by the window claim for ~S: ~A."
              (window-id window) (window-label window)
              (context-name (window-claim-context claim)) problem)
        (setf (window-attributes window) attributes))))

(defun claim-cell (wm claim)
  "The cell of WM that CLAIM's window enters: its context's for the monitor that stands for
the claim's (STANDING-MONITOR), else the LANDING-CELL."
  (let ((context (window-claim-context claim))
        (monitor (window-claim-monitor claim)))
    (if monitor
        (context-cell context (standing-monitor monitor))
        (landing-cell wm context))))

(defun admit-claimed-window (wm claim window)
  "Admit WINDOW to CLAIM's context, in its CLAIM-CELL, the placement an adoption with a
claim makes: write CLAIM's attributes, then float WINDOW at the claim's box, with no seat,
no focus, no WINDOW-ARRIVED, no tree edit and no hint taken, or, with no box, place it as
PLACE-ADOPTED does, whose answer this returns (design § Adoption with claims)."
  (tag-claimed-window claim window)
  (let ((cell (claim-cell wm claim))
        (box (window-claim-box claim)))
    (cond (box
           (add-floating cell (child window 1 (adoption-marks window) nil box))
           t)
          (t (place-adopted wm window cell)))))

(defun place-new-window (wm window now)
  "Place WINDOW, new and in no context, by the claim that names it, else where the
focus leads (PLACE-ADOPTED), and return NIL. But when no claim names it and some claim would
make it wait at NOW, place nothing and return the internal real time its wait
ends, or :SIZE for one that waits for its client's size (PLACE-ADOPTED)."
  (let (claim claims)
    (cond ((setf claim (window-claim-for wm window))
           (unless (admit-claimed-window wm claim window) :size))
          ((setf claims (holding-claims wm window now))
           (hold-deadline now *activation-wait* claims))
          (t
           (unless (place-adopted wm window) :size)))))

(defun settle-adopted-claims (wm)
  "Finish every claim of WM that CLAIM-SETTLES-P answers true for: remove them all
from WM's claims first, then call each one's callback once with its window,
each as one CALL-UNIT, so a failing callback is reported and rolled back and
cannot stop the others or leave a claim pending. A settled claim whose
window river closed first is removed without its callback: the window it names
is gone. The callbacks run after the new marks clear, so none can make a window
be adopted twice (design § Adoption with claims, DEC-287). Returns the claims
it settled."
  (let ((settled (remove-if-not (lambda (claim) (claim-settles-p wm claim))
                                (wm-window-claims wm))))
    (when settled
      (setf (wm-window-claims wm)
            (remove-if (lambda (claim) (member claim settled :test #'eq))
                       (wm-window-claims wm)))
      (dolist (claim settled)
        (let ((window (window-claim-window claim))
              (callback (window-claim-callback claim)))
          (when (and callback (not (window-closed-p window)))
            (call-unit "a window claim's callback"
                        (lambda () (funcall callback window)))))))
    settled))
