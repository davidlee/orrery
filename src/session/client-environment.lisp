;;;; What a client is given of orrery's environment (SL-057 design § On every
;;;; launch).
;;;;
;;;; A launcher that changes a variable NAME for orrery's own use first saves it,
;;;; as a private pair of variables:
;;;;
;;;;   ORRERY_HAD_NAME  "1" when NAME was set; anything else: it was absent
;;;;   ORRERY_OLD_NAME  NAME's exact value then, empty included, when it was set
;;;;
;;;; A launcher that finds a pair leaves it, since one that ran before it has saved
;;;; the user's value. In sh, for NAME = X, before X is changed:
;;;;
;;;;   [ "${ORRERY_HAD_X+1}" ] || export ORRERY_HAD_X="${X+1}" ORRERY_OLD_X="${X-}"
;;;;
;;;; One that cannot save what it changes states ORRERY_HAD_NAME=0 instead, and a
;;;; client is given no NAME.
;;;;
;;;; A client is given each saved NAME as it was: set to the value, or unset. A
;;;; variable with no pair is passed on as it is. Every name beginning
;;;; ORRERY_HAD_ or ORRERY_OLD_ is private, and never reaches a client.

(in-package #:orrery.session)

(defun saved-name (variable)
  "NAME when VARIABLE is ORRERY_HAD_NAME, else NIL."
  (and (uiop:string-prefix-p "ORRERY_HAD_" variable)
       (subseq variable (length "ORRERY_HAD_"))))

(defun client-environment-words (environment)
  "The words with which env gives a client what ENVIRONMENT, a list of
\"NAME=value\", held before a launcher changed it: every -u, then every
assignment, since env takes its options first."
  (let ((variables (loop for entry in environment
                         for equals = (position #\= entry)
                         when equals collect (cons (subseq entry 0 equals)
                                                   (subseq entry (1+ equals))))))
    (flet ((old-value (name)
             (cdr (assoc (uiop:strcat "ORRERY_OLD_" name) variables :test #'string=))))
      (loop for (variable . value) in variables
            for name = (saved-name variable)
            when (or name (uiop:string-prefix-p "ORRERY_OLD_" variable))
              collect variable into unset
            when name
              if (string= value "1")
                collect (format nil "~A=~@[~A~]" name (old-value name)) into restored
              else
                collect name into unset
            finally (return (append (loop for variable in unset
                                          collect "-u" collect variable)
                                    restored))))))
