(in-package #:orrery/tests)

;;;; The bindings' table of proxies, which every connection of the image shares:
;;;; two connections, each on a thread of its own, do not lose one another's
;;;; proxies. No libwayland object is behind these pointers.

(def-suite* proxies :in :unit)

(defun proxy-at (address)
  "A new proxy, registered under the pointer ADDRESS names."
  (let ((proxy (make-instance 'wl-core:wayland-proxy)))
    (wl-core:set-proxy-pointer proxy (cffi:make-pointer address) :install-dispatcher nil)
    proxy))

(defun call-with-proxy-freed-by (free function)
  "Call FUNCTION while destroying a proxy calls FREE with its pointer, in place of
libwayland's own."
  (call-with-definitions (list (cons 'wl-core::wl-proxy-destroy free)) function))

(test a-proxy-at-an-address-just-freed-is-kept
  "An address is free for another thread's proxy as soon as libwayland frees it."
  (let ((new nil))
    (call-with-proxy-freed-by
     (lambda (pointer) (setf new (proxy-at (cffi:pointer-address pointer))))
     (lambda () (wl-core:destroy-proxy (proxy-at 16))))
    (is (eq new (wl-core:find-proxy (cffi:make-pointer 16))))
    (wl-core:destroy-proxy new :destroy-pointer nil)))

(defun proxies-lost (thread)
  "How many of the proxies THREAD, a number below 4, registers and drops, it does
not find in between; NIL when the table fails under it."
  (ignore-errors
   (loop for number below 20000
         for address = (* 16 (+ 2 thread (* 4 number)))
         for proxy = (proxy-at address)
         count (not (eq proxy (wl-core:find-proxy (cffi:make-pointer address))))
         do (wl-core:destroy-proxy proxy :destroy-pointer nil))))

(test threads-do-not-lose-each-others-proxies
  (is (equal '(0 0 0 0)
             (mapcar #'result-of
                     (loop for thread below 4
                           collect (sb-thread:make-thread #'proxies-lost
                                                          :arguments (list thread)))))))
