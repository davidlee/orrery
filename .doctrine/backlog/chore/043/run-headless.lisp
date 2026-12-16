;;;; CHR-043: run clock-spike.lisp against a headless river, empty and then with
;;;; eight foot windows. From the repository root:
;;;;   nix develop -c sbcl --script .doctrine/backlog/chore/043/run-headless.lisp

(require :asdf)
(asdf:initialize-source-registry
 (list :source-registry (list :directory (uiop:getcwd))
       (list :tree (merge-pathnames "vendor/" (uiop:getcwd))) :inherit-configuration))
(let ((*standard-output* (make-broadcast-stream)))
  (asdf:load-system "orrery/integration")
  (load (merge-pathnames "clock-spike.lisp" *load-truename*)))

(in-package #:orrery/tests)

(with-test-root ((test-keymap))
  (with-manage-config
    (with-session ()
      (clock-spike:occlusion)
      (clock-spike:idle)
      (clock-spike:compare)
      (spawn-windows 8)
      (clock-spike:compare))))
