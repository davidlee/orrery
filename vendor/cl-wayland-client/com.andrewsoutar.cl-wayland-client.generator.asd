;;; orrery: cxml ships its DOM as the system "cxml/dom", not "cxml-dom", so
;;; tell package inference where the package CXML-DOM lives.
(asdf:register-system-packages "cxml/dom" '(#:cxml-dom))

(asdf:defsystem #:com.andrewsoutar.cl-wayland-client.generator
  :class asdf:package-inferred-system
  :depends-on (#:com.andrewsoutar.cl-wayland-client.generator/generator))
