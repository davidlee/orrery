(in-package #:orrery.wm)

;;; Protocol objects: making one at most once, and releasing one by the request
;;; its version offers.

(defmacro ensure-protocol-object (place (object new) &body send)
  "PLACE's object; when PLACE is NIL, the object NEW makes, bound to OBJECT for
SEND, which sends the request that creates it in the compositor. The object is
stored before SEND, so a failed send is never repeated: a second request can be
a protocol error. PLACE's subforms are evaluated more than once."
  `(or ,place
       (let ((,object ,new))
         (setf ,place ,object)
         ,@send
         ,object)))

(defun version-at-least-p (proxy since)
  "True when PROXY's interface is bound at SINCE or later: a request since that
version can be marshalled, and one before it cannot."
  (<= since (version proxy)))

(defun release-proxy (proxy since release)
  "Release PROXY by RELEASE when its interface is bound at SINCE or later; before
SINCE, destroy it on the client side only."
  (if (version-at-least-p proxy since)
      (funcall release proxy)
      (wayland-destroy proxy)))
