;;;; orrery.asd

(defsystem "orrery"
  :description "A tiling window manager for the river compositor."
  :license "MIT"
  :depends-on ("alexandria"
               "com.andrewsoutar.cl-wayland-client"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1")
  :pathname "src/"
  :serial t
  :components ((:file "package")
               (:file "geometry")
               (:file "layout")
               (:file "mailbox")
               (:file "wm")
               (:file "river")
               (:file "session"))
  :in-order-to ((test-op (test-op "orrery/tests"))))

(defsystem "orrery/tests"
  :description "Unit tests: no compositor needed."
  :depends-on ("orrery" "fiveam"
               "com.andrewsoutar.cl-wayland-client.generator"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1")
  :pathname "t/"
  :serial t
  :components ((:file "package")
               (:file "layout")
               (:file "mailbox")
               (:file "generator"))
  :perform (test-op (o c) (symbol-call :orrery/tests :run-suite :unit)))

(defsystem "orrery/integration"
  :description "Drives orrery against a headless river and real foot windows."
  :depends-on ("orrery/tests")
  :pathname "t/"
  :components ((:file "headless")
               (:file "spike" :depends-on ("headless")))
  :perform (test-op (o c) (symbol-call :orrery/tests :run-suite :integration)))
