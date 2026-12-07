(in-package #:orrery.wm)

;;; Guards: the WM thread runs work on another thread's behalf, and a fault in it
;;; must not take the session down. A guarded call says on stderr what failed and
;;; with what kind of condition, never the condition's text, which is arbitrary
;;; code's and may signal, recurse or be a lie about what happened.

(defun call-guarded (what function)
  "Call FUNCTION on behalf of WHAT, a string naming the step. A serious condition
it signals is reported and contained, and NIL returned; otherwise FUNCTION's
values are returned."
  (handler-case (funcall function)
    (serious-condition (condition)
      (report-guarded what condition)
      nil)))

(defun report-guarded (what condition)
  "Say on stderr that WHAT failed, naming CONDITION's type. The report, or a
stream that fails, is silent: a report must not be the fault it reports."
  (handler-case
      (let ((*print-pretty* nil))     ; no pprint dispatch: no user code
        (format *error-output* "~&orrery: ~A failed: ~S~%" what (type-of condition)))
    (serious-condition () nil)))

;;; The publish point: MANAGE's cleanup hands the state subscribers what the
;;; sequence left, when that differs from what they were given last. The whole
;;; publish runs guarded, since a condition from a cleanup would replace the one
;;; unwinding the sequence, and it walks no data by recursion, since it can run
;;; after the stack was exhausted. See design § The publish point.

(defun restore-unsettled-p (wm)
  "True while WM's restore is unsettled: the hold is on, or a restore is still
pending, :APPLYING included. Nothing is published then: the state before a
restore is not real state (DEC-202)."
  (or (wm-held-p wm) (wm-pending-restore wm)))

(defun add-state-subscriber (wm function)
  "Make FUNCTION a state subscriber of WM, called after those added before it;
return FUNCTION. When WM has published a state already, call FUNCTION at once
with NIL and that state, so a subscriber added after the first publish need not
wait for a change. Runs on the WM thread, like every reader of WM state."
  (setf (wm-state-subscribers wm)
        (append (wm-state-subscribers wm) (list function)))
  (let ((last (wm-published-state wm)))
    (when last
      (call-guarded "a state subscriber"
                    (lambda () (funcall function nil last)))))
  function)

(defun remove-state-subscriber (wm function)
  "Remove FUNCTION, compared with EQ, from WM's state subscribers; return
FUNCTION. A function WM does not have changes nothing. Runs on the WM thread."
  (setf (wm-state-subscribers wm)
        (remove function (wm-state-subscribers wm) :test #'eq))
  function)

(defun state-snapshot (wm)
  "The restart state WM holds now, as a snapshot: one live context per context
in WM's order, each with the cell's tree and floating list by reference; the
facts of each window river has identified and not closed, a window
still marked new being saved only when a cell holds it; and the primary seat's
stored history, each occurrence's cell replaced by its context's id. One pass
over the contexts, the windows and the history, and no recursion over data: it
runs in PUBLISH-STATE (design § The publish point)."
  (make-snapshot
   :contexts (loop for context in (wm-contexts wm)
                   for cell = (context-cell context)
                   collect (make-live-context
                            :id (context-id context)
                            :ordinal (context-ordinal context)
                            :name (context-name context)
                            :policy (context-new-window-policy context)
                            :visited-p (context-visited-p context)
                            :tree (cell-tree cell)
                            :floating (cell-floating cell)))
   :windows (loop for window in (wm-windows wm)
                  when (and (not (window-closed-p window))
                            (window-identifier window)
                            (or (not (window-new-p window))
                                ;; only a window still marked new pays
                                ;; for the lookup
                                (window-contexts wm window)))
                    collect (cons window
                                  (make-window-facts
                                   :identifier (window-identifier window)
                                   :id (window-id window)
                                   :box (window-floating-box window)
                                   :attributes (window-attributes window)
                                   :fullscreen-requested-p
                                   (window-fullscreen-requested-p window)
                                   :maximize-requested-p
                                   (window-maximize-requested-p window))))
   :focus (loop for occurrence in (seat-stored-history (primary-seat wm))
                for context = (cell-context wm (occurrence-cell occurrence))
                when context
                  collect (cons (context-id context)
                                (occurrence-window occurrence)))))

(defun publish-state (wm)
  "Hand WM's state subscribers the old and the new snapshot, in the order they
were added, when the state differs from the last one published; store the new
one first. Does nothing while the restore is unsettled. Signals nothing: the
whole publish, and each subscriber, runs in CALL-GUARDED, since it runs in
MANAGE's cleanup, where a condition would replace the one unwinding the
sequence."
  (call-guarded
   "publishing state"
   (lambda ()
     (unless (restore-unsettled-p wm)
       (let ((old (wm-published-state wm))
             (new (state-snapshot wm)))
         (unless (and old (snapshot-equal old new))
           (setf (wm-published-state wm) new)
           (dolist (subscriber (wm-state-subscribers wm))
             (call-guarded "a state subscriber"
                           (lambda () (funcall subscriber old new))))))))))
