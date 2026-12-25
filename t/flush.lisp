(in-package #:orrery/tests)

;;;; The bindings' flush onto a socket nobody reads (ISS-049), through the real
;;;; libwayland: the connection's other end is the test's own socket.

(def-suite* flush :in :unit)

(defparameter *sync-request-size* 12
  "The bytes a wl_display.sync request takes on the wire.")

(defun call-with-unread-display (function)
  "Call FUNCTION with a display connected to a socket of the test's own, and that
socket, which does not block and which nothing reads."
  (let* ((directory (fresh-temporary-directory "orrery-flush"))
         (path (uiop:native-namestring (merge-pathnames "wayland" directory)))
         (listener (make-bound-socket path :listen t))
         (display nil)
         (peer nil))
    (unwind-protect
         (progn
           (setf display (wl:wl-display-connect path)
                 peer (sb-bsd-sockets:socket-accept listener)
                 (sb-bsd-sockets:non-blocking-mode peer) t)
           (funcall function display peer))
      (when display (wl:wl-display-disconnect display))
      (when peer (sb-bsd-sockets:socket-close peer))
      (sb-bsd-sockets:socket-close listener)
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(defun send-sync (display)
  "Send one request on DISPLAY and flush; return what the flush does."
  (let ((callback (make-instance 'wl:wl-callback)))
    (wl:wl-display-sync display callback)
    (wl-core:destroy-proxy callback)
    (wl:wl-display-flush display)))

(defun syncs-until-full (display)
  "Send requests on DISPLAY until a flush sends nothing; return how many. A
socket that never fills fails the test."
  (or (loop for count from 1 to 100000
            when (eql 0 (send-sync display)) return count)
      (error "The socket did not fill.")))

(defun bytes-waiting (peer)
  "Read all that PEER holds now; return how many bytes."
  (loop with buffer = (make-array 65536 :element-type '(unsigned-byte 8))
        for count = (nth-value 1 (sb-bsd-sockets:socket-receive peer buffer nil))
        while (and count (plusp count))
        sum count))

(test a-flush-onto-a-full-socket-loses-nothing
  (call-with-unread-display
   (lambda (display peer)
     (let ((sent (* *sync-request-size* (+ 1000 (syncs-until-full display)))))
       (loop repeat 1000 do (send-sync display))
       (let ((received (bytes-waiting peer)))
         (is (< received sent) "the socket held everything")
         (wl:wl-display-flush display)
         (is (= sent (+ received (bytes-waiting peer)))))))))

(test a-flush-to-a-closed-peer-signals
  (call-with-unread-display
   (lambda (display peer)
     (sb-bsd-sockets:socket-close peer)
     (signals error (send-sync display)))))
