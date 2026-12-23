(uiop:define-package #:com.andrewsoutar.cl-wayland-client
  (:nicknames #:com.andrewsoutar.cl-wayland-client/protocol)
  (:use #:cl #:cffi #:com.andrewsoutar.cl-wayland-client/core)
  (:use-reexport #:com.andrewsoutar.cl-wayland-client.protocol/wayland)
  (:export #:wl-display-connect #:wl-display-disconnect #:wl-display-dispatch #:wayland-destroy)
  (:export #:wl-display-flush #:wl-display-roundtrip))
(cl:in-package #:com.andrewsoutar.cl-wayland-client/protocol)

(defcfun (%wl-display-connect "wl_display_connect" :library libwayland-client) :pointer
  (name :string))
(defun wl-display-connect (name)
  (set-proxy-pointer
   (make-instance 'wl-display :version 0)
   (let ((pointer (%wl-display-connect (or name (null-pointer)))))
     (when (null-pointer-p pointer)
       (error "Couldn't connect to ~:[default wayland display~;wayland display ~:*~A~]" name))
     pointer)
   :install-dispatcher nil))

(defcfun (%wl-display-disconnect "wl_display_disconnect" :library libwayland-client) :void
  (display :pointer))
(defun wl-display-disconnect (display)
  ;; orrery: forget the display before it is freed, as DESTROY-PROXY does.
  (let ((pointer (pointer display)))
    (destroy-proxy display :destroy-pointer nil)
    (%wl-display-disconnect pointer))
  (values))

(defcfun (%wl-display-dispatch "wl_display_dispatch" :library libwayland-client) :int
  (display :pointer))
(defun com.andrewsoutar.cl-wayland-client/protocol:wl-display-dispatch (display)
  (let ((ret (%wl-display-dispatch (pointer display))))
    (if (minusp ret)
        (error "Error dispatching events")
        ret)))

;;; orrery: libwayland may send requests from any thread, so another thread
;;; can flush its requests while the event thread blocks in dispatch.
(defmacro define-display-call (name c-name)
  (let ((%name (intern (format nil "%~A" name))))
    `(progn
       (defcfun (,%name ,c-name :library libwayland-client) :int
         (display :pointer))
       (defun ,name (display)
         (let ((ret (,%name (pointer display))))
           (if (minusp ret)
               (error "~A failed" ,c-name)
               ret))))))

(define-display-call wl-display-flush "wl_display_flush")
(define-display-call wl-display-roundtrip "wl_display_roundtrip")
