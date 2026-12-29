(in-package #:orrery/tests)

;;; The vendored generator: cross-protocol dependency discovery (SL-001), where
;;; the XML is found, and the native interfaces it fills (SL-057). Discovery and
;;; loaded-binding tests read protocols/, then the dev shell's protocol XML.

(def-suite* generator :in :unit)

(defparameter *protocol-system* "com.andrewsoutar.cl-wayland-client.protocol")

(defun protocol-package (subname)
  (find-package (string-upcase (format nil "~A/~A" *protocol-system* subname))))

;;; Loaded bindings

(test xkb-bindings-use-window-management
  (is (member (protocol-package "stable/river-window-management-v1")
              (package-use-list (protocol-package "stable/river-xkb-bindings-v1")))))

(test xkb-sees-seat-enum-marshaller
  (let ((symbol (find-symbol "RIVER-SEAT-V1-MARSHAL-MODIFIERS"
                             (protocol-package "stable/river-xkb-bindings-v1"))))
    (is (fboundp symbol))
    (is (eq (protocol-package "stable/river-window-management-v1")
            (symbol-package symbol)))))

;;; Pure functions, on inline XML

(defun protocol-document (&rest interfaces)
  "A parsed <protocol> document holding INTERFACES, each an XML string."
  (cxml:parse-rod (format nil "<protocol name=\"fixture\">~{~A~}</protocol>" interfaces)
                  (cxml-dom:make-dom-builder)))

(defun interface-xml (name &rest args)
  "An <interface> NAME with one request taking ARGS, each a plist of
:interface and :enum attribute values."
  (format nil "<interface name=\"~A\" version=\"1\"><request name=\"r\">~
               ~:{<arg name=\"a\" type=\"uint\"~@[ interface=\"~A\"~]~@[ enum=\"~A\"~]/>~}~
               </request></interface>"
          name
          (mapcar (lambda (arg) (list (getf arg :interface) (getf arg :enum))) args)))

(defun index (&rest names-and-subnames)
  (let ((table (make-hash-table :test 'equal)))
    (loop for (name subname) on names-and-subnames by #'cddr
          do (setf (gethash name table) subname))
    table))

(test references-exclude-own-interfaces
  (is (equal '("b_v1" "wl_surface")
             (gen::referenced-interfaces
              (protocol-document
               (interface-xml "a_v1" '(:interface "a_v1") '(:interface "b_v1"))
               (interface-xml "d_v1" '(:interface "a_v1") '(:interface "wl_surface")
                              '(:interface "b_v1")))))))

(test references-include-enum-interfaces
  (is (equal '("c_v1")
             (gen::referenced-interfaces
              (protocol-document
               (interface-xml "a_v1" '(:enum "c_v1.mode") '(:enum "own")))))))

(test dependencies-map-through-index
  (is (equal '("wayland" "stable/b")
             (gen::protocol-dependencies
              "stable/self"
              (protocol-document
               (interface-xml "a_v1" '(:interface "wl_surface") '(:interface "b_v1")
                              '(:enum "c_v1.mode") '(:interface "x_v1")))
              (index "wl_surface" "wayland" "b_v1" "stable/b" "c_v1" "stable/b"
                     "x_v1" "stable/self")))))

(test unknown-reference-signals-error
  (let ((message (handler-case
                     (gen::protocol-dependencies
                      "stable/self"
                      (protocol-document (interface-xml "a_v1" '(:interface "missing_v1")))
                      (index))
                   (error (e) (princ-to-string e)))))
    (is (search "missing_v1" message))))

;;; Discovery, against the dev shell's protocol XML

(defun system-names (&rest subnames)
  (mapcar (lambda (subname) (format nil "~A/~A" *protocol-system* subname)) subnames))

(defun dependencies-of (subname)
  (gen::generated-system-dependencies (asdf:find-system *protocol-system*) subname))

(test xkb-bindings-depends-on-window-management
  (is (equal (system-names "wayland" "stable/river-window-management-v1")
             (dependencies-of "stable/river-xkb-bindings-v1"))))

(test river-cross-references-discovered
  (is (equal (system-names "wayland" "stable/river-window-management-v1")
             (dependencies-of "stable/river-layer-shell-v1")))
  (dolist (subname '("stable/river-libinput-config-v1" "stable/river-xkb-config-v1"))
    (is (member (first (system-names "stable/river-input-management-v1"))
                (dependencies-of subname) :test #'equal)
        "~A should depend on river-input-management-v1" subname)))

(test window-management-depends-only-on-wayland
  (is (equal (system-names "wayland")
             (dependencies-of "stable/river-window-management-v1"))))

(test shared-interface-name-resolves-to-stable
  ;; xdg_surface is defined in stable/xdg-shell and unstable/xdg-shell-v5.
  (is (equal "stable/xdg-shell/xdg-shell"
             (gethash "xdg_surface" (gen::interface-index)))))

;;; Index robustness, against a temporary protocol root

(defun call-with-protocol-root (files function)
  "Call FUNCTION with the environment's protocol roots narrowed to a fresh
directory holding FILES, an alist of subname → XML text. The repository's
protocols/ is still searched first."
  (let* ((root (uiop:ensure-directory-pathname
                (format nil "~Aorrery-protocols-~36R/"
                        (uiop:native-namestring (uiop:temporary-directory))
                        (random (expt 36 8) (make-random-state t)))))
         (variables '("WAYLAND_PROTOCOL_DIRS" "XDG_DATA_HOME" "XDG_DATA_DIRS"))
         (saved (mapcar #'uiop:getenv variables)))
    (unwind-protect
         (progn
           (loop for (subname . text) in files
                 for file = (uiop:subpathname root subname :type "xml")
                 do (ensure-directories-exist file)
                    (with-open-file (out file :direction :output)
                      (write-string text out)))
           (dolist (variable variables)
             (setf (uiop:getenv variable) (uiop:native-namestring root)))
           (funcall function))
      (loop for variable in variables
            for value in saved
            do (setf (uiop:getenv variable) (or value "")))
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(defmacro with-protocol-root ((&rest files) &body body)
  `(call-with-protocol-root (list ,@files) (lambda () ,@body)))

(defparameter *defining-protocol*
  '("a/defining" . "<protocol name=\"defining\"><interface name=\"p_v1\" version=\"1\"/></protocol>"))

(test index-skips-non-protocol-xml
  (with-protocol-root (*defining-protocol*
                       '("b/other" . "<schema><interface name=\"q_v1\" version=\"1\"/></schema>"))
    (let ((index (gen::interface-index)))
      (is (equal "a/defining" (gethash "p_v1" index)))
      (is (null (gethash "q_v1" index))))))

(test malformed-protocol-xml-signals-naming-file
  (with-protocol-root (*defining-protocol* '("c/broken" . "<protocol"))
    (let ((message (handler-case (progn (gen::interface-index) nil)
                     (error (e) (princ-to-string e)))))
      (is (search "c/broken.xml" message)))))

;;; The repository's protocols come first (SL-057)

(defun orrery-protocols ()
  "Subnames of the protocols system orrery is built from."
  (let ((prefix (concatenate 'string *protocol-system* "/")))
    (cons "wayland"
          (loop for name in (asdf:system-depends-on (asdf:find-system "orrery"))
                when (and (stringp name) (uiop:string-prefix-p prefix name))
                  collect (subseq name (length prefix))))))

(defun empty-protocol (subname)
  (cons subname "<protocol name=\"decoy\"/>"))

(test orrerys-protocols-come-from-the-repository
  (let ((repository (asdf:system-relative-pathname "orrery" "protocols/")))
    (call-with-protocol-root
     (mapcar #'empty-protocol (orrery-protocols))
     (lambda ()
       (dolist (subname (orrery-protocols))
         (let ((pinned (probe-file (uiop:subpathname repository subname :type "xml"))))
           (is-true pinned "~A has no file under protocols/" subname)
           (is (equal pinned (gen::find-protocol-xml subname)))))))))

(test a-protocol-the-repository-lacks-comes-from-the-environment
  (with-protocol-root ((empty-protocol "a/elsewhere"))
    (is (uiop:subpathp (gen::find-protocol-xml "a/elsewhere")
                       (first (uiop:getenv-absolute-directories "WAYLAND_PROTOCOL_DIRS"))))))

;;; The native interfaces, made again (SL-057)

(defun proxy-classes ()
  "Every generated proxy class: the direct subclasses of WAYLAND-PROXY that
have an interface."
  (remove-if-not #'proxy-interface
                 (sb-mop:class-direct-subclasses
                  (find-class 'com.andrewsoutar.cl-wayland-client/core:wayland-proxy))))

(defun native-interfaces (classes)
  "What the interfaces of CLASSES hold, each type address replaced by the name of
the interface of CLASSES at that address (left a number when there is none); and
their addresses."
  (let ((names (make-hash-table))
        (addresses '()))
    (dolist (class classes)
      (let ((pointer (proxy-interface class)))
        (push (cffi:pointer-address pointer) addresses)
        (setf (gethash (cffi:pointer-address pointer) names)
              (first (read-interface pointer)))))
    (flet ((named (message)
             (destructuring-bind (name signature . types) message
               (list* name signature
                      (mapcar (lambda (type) (gethash type names type)) types)))))
      (values (mapcar (lambda (class)
                        (destructuring-bind (name version requests events)
                            (read-interface (proxy-interface class))
                          (list name version
                                (mapcar #'named requests)
                                (mapcar #'named events))))
                      classes)
              (nreverse addresses)))))

(test interfaces-made-again-refer-only-to-each-other
  (let ((classes (proxy-classes)))
    (is (< 1 (length classes)))
    (multiple-value-bind (contents addresses) (native-interfaces classes)
      (loop repeat 2
            do (com.andrewsoutar.cl-wayland-client/core:rebuild-interfaces)
               (multiple-value-bind (again new-addresses) (native-interfaces classes)
                 (is (null (intersection addresses new-addresses)))
                 ;; A reference to a struct from before the call stays a
                 ;; number, so these differ.
                 (is (equal contents again))
                 (setf addresses new-addresses))))))

(defun reload-protocol (subname)
  "Load the compiled bindings of protocol SUBNAME again."
  (let ((system (format nil "~A/~A" *protocol-system* subname)))
    (handler-bind ((sb-kernel:redefinition-warning #'muffle-warning))
      (load (first (asdf:output-files 'asdf:compile-op
                                      (asdf:find-component system "generated")))))))

(test a-protocol-loads-again-after-the-interfaces-are-made-again
  ;; viewporter has no events, so loading it again replaces no handler.
  (let ((classes (proxy-classes)))
    (com.andrewsoutar.cl-wayland-client/core:rebuild-interfaces)
    (multiple-value-bind (contents addresses) (native-interfaces classes)
      (reload-protocol "stable/viewporter/viewporter")
      (multiple-value-bind (again new-addresses) (native-interfaces classes)
        (is (equal addresses new-addresses))
        (is (equal contents again))))))
