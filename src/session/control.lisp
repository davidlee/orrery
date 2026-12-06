;;;; Control: one request line in, one reply line out. ANSWER is the one place a
;;;; condition from the WM thread becomes an error name, and *command-table*'s
;;;; provider is how a server reads the table now published. See SL-011 design
;;;; § The socket server → Serving.

(in-package #:orrery.session)

(defun current-command-table ()
  "The command table now published: *command-table*, read when called."
  *command-table*)

(defun answer (line provider)
  "The reply line to LINE, one request, against the table PROVIDER returns.
Provider is called once, and that table serves lookup, validation and the call.
A request that is malformed, names no command or has bad arguments is answered
here, posting nothing to the WM thread; the rest is called on the WM thread.
Conditions from that call each become one error name: not-running and
no-answer, or failed for a call that signalled an error or left without
returning."
  (let* ((table (funcall provider))
         (request (parse-request line))
         (call (if (request-error-p request)
                   request
                   (validate-request request table))))
    (encode-reply
     (if (request-error-p call)
         (request-error-reply call)
         (handler-case
             (call-in-wm (lambda () (perform-call call table)))
           ;; Outside the handlers: a fault building the reply is not the
           ;; command's, so it is not failed (the serving loop's internal).
           (:no-error (outcome) (outcome-reply call outcome))
           (not-running (condition)
             (error-reply "not-running" (princ-to-string condition)))
           (no-answer (condition)
             (error-reply "no-answer" (princ-to-string condition)))
           ((or call-unwound error) (condition)
             (error-reply "failed" (princ-to-string condition))))))))
