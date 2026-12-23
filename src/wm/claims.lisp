(in-package #:orrery.wm)

;;; Window claims (SL-030): a one-shot promise that the first new window a
;;; predicate accepts goes to a named context as a float, at a box, and that a
;;; callback runs once it is adopted. Claiming the window before it is placed
;;; keeps a pad's launch from disturbing the workspace (DEC-287), and the claim
;;; is generic, not pad-specific, so window rules can reuse it. Only this file
;;; writes WM-WINDOW-CLAIMS. See design § The claim, § Adoption with claims.

(defstruct (window-claim (:constructor make-window-claim
                             (key predicate context box callback deadline)))
  "A pending admission of one new window."
  (key nil :read-only t)        ; identifies the claim; one claim per key
  (predicate nil :read-only t)  ; (window) -> true when the window is the one claimed
  (context nil :read-only t)    ; where the window goes, as a float
  (box nil :read-only t)        ; its floating box, a rect of fractions of the padded area
  (callback nil :read-only t)   ; (window) -> anything, once, after adoption; or NIL
  (deadline nil :read-only t)   ; internal real time after which an unmatched claim expires
  (window nil))                 ; the window it matched, once matched

(define-owned-slots window-claim
  :owned (window))

(defun window-claim-by-key (key &optional (wm *wm*))
  "The claim of WM under KEY, compared with EQUAL, or NIL."
  (find key (wm-window-claims wm) :key #'window-claim-key :test #'equal))

(defun add-window-claim (key predicate context box
                         &key callback (lifetime 10) (wm *wm*))
  "Claim the next new window PREDICATE accepts for CONTEXT, as a float at BOX,
replacing any claim under KEY; it expires LIFETIME seconds from now if no
window matches. BOX is (x y width height) of fractions of the padded area, and
the claim stores it as the rect it becomes, as every writer of a window's
floating box does (F-1). Signals, storing nothing, when BOX is NIL or
BOX-PROBLEM finds a problem with it (design § The claim, DEC-287). Returns the
claim."
  (let ((problem (if box (box-problem box) "none was given")))
    (when problem
      (error "orrery: a window claim needs a box of four rationals with a positive ~
              width and height: ~A."
             problem)))
  (let ((claim (make-window-claim
                key predicate context (apply #'rect box) callback
                (round (+ (get-internal-real-time)
                          (* lifetime internal-time-units-per-second))))))
    (setf (wm-window-claims wm)
          (append (remove key (wm-window-claims wm)
                          :key #'window-claim-key :test #'equal)
                  (list claim)))
    claim))

(defun remove-window-claim (key &optional (wm *wm*))
  "Drop the claim under KEY, if any (design § The claim)."
  (setf (wm-window-claims wm)
        (remove key (wm-window-claims wm) :key #'window-claim-key :test #'equal)))

(defun drop-window-claims (wm)
  "Drop every claim of WM (design § Install keeps every pad: a claim made during
the startup hold is dropped with the rest)."
  (setf (wm-window-claims wm) nil))

;;; The sweep: what an adoption drops before it places anything

(defun claim-expired-p (claim now)
  "True when CLAIM is unmatched and its deadline is before NOW."
  (and (null (window-claim-window claim))
       (< (window-claim-deadline claim) now)))

(defun stale-claim-p (wm claim)
  "True when CLAIM may not be honoured though its deadline has not passed: its
window closed before its adoption completed (RV-156 F-12), or its context is no
longer one of WM's (F-13)."
  (let ((window (window-claim-window claim)))
    (or (not (member (window-claim-context claim) (all-contexts wm) :test #'eq))
        (and window
             (window-closed-p window)
             (window-new-p window)))))

(defun claim-abandoned-p (wm claim now)
  "True when CLAIM may not be honoured in WM at NOW: expired or stale."
  (or (claim-expired-p claim now)
      (stale-claim-p wm claim)))

(defun window-claim-pending-p (key &optional (wm *wm*))
  "True when a claim under KEY waits for a window: not abandoned, and either
unmatched or bound to a window whose adoption has not completed. Reads the
closed and new marks itself, so the answer is right before the next sweep
\(design § Adoption with claims, EX-5)."
  (let ((claim (window-claim-by-key key wm)))
    (and claim
         (not (claim-abandoned-p wm claim (get-internal-real-time)))
         (or (null (window-claim-window claim))
             (window-new-p (window-claim-window claim))))))

(defun sweep-window-claims (wm now)
  "Drop every dead claim of WM: those CLAIM-ABANDONED-P answers true for, so a
key can launch again. Runs at the start of every adoption, whether or not a
window is new, so no dead claim outlives the sequence that could clear it
\(design § Adoption with claims). Returns the surviving claims."
  (setf (wm-window-claims wm)
        (remove-if (lambda (claim) (claim-abandoned-p wm claim now))
                   (wm-window-claims wm))))

;;; Adoption: the claim a window takes, and what becomes of the claim

(defun window-claim-for (wm window)
  "The claim that adopts WINDOW: the one already bound to it, else the oldest
unmatched claim whose predicate accepts it, which this binds to WINDOW before
returning it, so a retried adoption finds the same claim and no other window
can use it (design § Adoption with claims). A predicate judges WINDOW: one that
signals an ERROR counts as no match and is reported to the sink (an interrupt
is not an opinion about a window, and passes). NIL when no claim names it."
  (or (find window (wm-window-claims wm) :key #'window-claim-window :test #'eq)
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

(defun admit-claimed-window (claim window)
  "Admit WINDOW to CLAIM's context as a float at the claim's box: the placement
an adoption with a claim makes in place of PLACE-IN-CONTEXT, with no seat, no
focus, no WINDOW-ARRIVED, no tree edit and no hint taken (design § Adoption with
claims). Returns WINDOW."
  (let ((cell (context-cell (window-claim-context claim))))
    (add-floating cell (child window 1 (adoption-marks window) nil
                              (window-claim-box claim)))
    window))

(defun settle-adopted-claims (wm)
  "Finish every claim of WM whose window the adoption completed: remove them all
from WM's claims first, then call each one's callback once with its window,
each through CALL-CONTAINED, so a failing callback is reported and contained
and cannot stop the others or leave a claim pending. A settled claim whose
window river closed first is removed without its callback: the window it names
is gone. The callbacks run after the new marks clear, so none can make a window
be adopted twice (design § Adoption with claims, DEC-287). Returns the claims
it settled."
  (let ((settled (remove-if-not
                  (lambda (claim)
                    (let ((window (window-claim-window claim)))
                      (and window (not (window-new-p window)))))
                  (wm-window-claims wm))))
    (when settled
      (setf (wm-window-claims wm)
            (remove-if (lambda (claim) (member claim settled :test #'eq))
                       (wm-window-claims wm)))
      (dolist (claim settled)
        (let ((window (window-claim-window claim))
              (callback (window-claim-callback claim)))
          (when (and callback (not (window-closed-p window)))
            (call-contained "a window claim's callback"
                            (lambda () (funcall callback window)))))))
    settled))
