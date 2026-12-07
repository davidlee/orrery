;;;; What the publish point's tests share: a subscriber that records what it
;;;; was given, and the names of a snapshot's contexts.

(in-package #:orrery/tests)

(defun publish-recorder ()
  "A state subscriber that records its calls, and a function that returns them:
\(values SUBSCRIBER CALLS). CALLS gives a list of (OLD NEW), oldest first."
  (let ((calls '()))
    (values (lambda (old new)
              (push (list old new) calls))
            (lambda ()
              (reverse calls)))))

(defun snapshot-names (snapshot)
  "The name of each context of SNAPSHOT, in its order: a string or NIL."
  (mapcar #'live-context-name (snapshot-contexts snapshot)))
