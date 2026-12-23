;;;; orrery as the session's window manager. Run it through scripts/session,
;;;; which gives SBCL the options it needs; see there. River's init command:
;;;;
;;;;   river -c /path/to/orrery/scripts/session
;;;;
;;;; with an SBCL on PATH that has orrery's Lisp dependencies (the flake's).
;;;; With the debugger disabled, an error orrery cannot skip ends the process,
;;;; and river then runs with no window manager.

(require :asdf)

(let ((root (uiop:pathname-parent-directory-pathname
             (uiop:pathname-directory-pathname *load-truename*))))
  (asdf:initialize-source-registry
   `(:source-registry (:directory ,root)
                      (:tree ,(merge-pathnames "vendor/" root))
                      :inherit-configuration)))

(asdf:load-system "orrery")
;; The launcher alone removes a socket file a crash left behind; orrery's own
;; start never removes a file (DEC-426).
(uiop:symbol-call '#:orrery.session '#:remove-stale-control-socket)
(uiop:symbol-call '#:orrery '#:main)
