;;;; Reading the native wl_interface structs the bindings fill.

(in-package #:orrery/tests)

(defun proxy-interface (class)
  "The address of the native interface of CLASS, a Wayland proxy class or its
name, as its WAYLAND-INTERFACE method answers it; NIL for a class with none."
  (let ((class (if (symbolp class) (find-class class) class)))
    (sb-mop:finalize-inheritance class)
    (let ((prototype (sb-mop:class-prototype class))
          (generic #'com.andrewsoutar.cl-wayland-client/core:wayland-interface))
      (when (compute-applicable-methods generic (list prototype))
        (funcall generic prototype)))))

(defun message-types (signature)
  "How many entries the types array of a message with SIGNATURE has: one per
argument, the untyped new_id's three (\"sun\") counted once."
  (let ((untyped (search "sun" signature)))
    (- (count-if #'alpha-char-p signature)
       (if untyped 2 0))))

(defun read-interface (pointer)
  "The native interface at POINTER: (name version requests events), each message
(name signature . type-addresses), a null type being 0."
  (labels ((core (name)
             (find-symbol (string name) "COM.ANDREWSOUTAR.CL-WAYLAND-CLIENT/CORE"))
           (slot (pointer struct name)
             (cffi:foreign-slot-value pointer (list :struct (core struct)) (core name)))
           (message (messages index)
             (let* ((message (cffi:mem-aptr messages (list :struct (core :wayland-message)) index))
                    (signature (slot message :wayland-message :signature))
                    (types (slot message :wayland-message :types)))
               (list* (slot message :wayland-message :name)
                      signature
                      (loop for i below (message-types signature)
                            collect (cffi:pointer-address (cffi:mem-aref types :pointer i))))))
           (messages (count array)
             (loop for i below (slot pointer :wayland-interface count)
                   collect (message (slot pointer :wayland-interface array) i))))
    (list (slot pointer :wayland-interface :name)
          (slot pointer :wayland-interface :version)
          (messages :method-count :methods)
          (messages :event-count :events))))
